#!/usr/bin/env python3
"""Fast Track 2.0: batch candidate JPEG review and opt-in approved asset import.

No image model is bundled. Candidate images must actually exist on disk.
A technical PASS alone never approves an image; a source-locked actual visual
review plus explicit per-image import authorization is required.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

from visual_batch_engine import review_candidate
from cooking_visual_adapter import build as current_cooking_plan

ROOT = Path(__file__).resolve().parents[1]
ID = re.compile(r"recipe_\d{6}\Z")


def write(path: Path, obj: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, sort_keys=False, indent=2) + "\n",
                    encoding="utf-8")


def safe_review_evidence(raw: dict, sha: str, request: dict, references: set[str]) -> bool:
    if raw.get("approveForApp") is not True or raw.get("rights") != "original":
        return False
    if raw.get("mode") != "ACTUAL_IMAGE_REVIEW":
        return False
    if not isinstance(raw.get("reviewedAt"), str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", raw["reviewedAt"]):
        return False
    if not isinstance(raw.get("note"), str) or len(raw["note"].strip()) < 40:
        return False
    refs = raw.get("referenceIds")
    if (not isinstance(refs, list) or not all(isinstance(x, str) for x in refs)
            or len(set(refs)) < 3 or not set(refs) <= references):
        return False
    return (raw.get("candidateSha256") == sha
            and raw.get("requestFingerprint") == request["requestFingerprint"]
            and raw.get("styleReferenceFingerprint") == request["styleReferenceFingerprint"]
            and raw.get("foodIdentityPass") is True
            and raw.get("stylePass") is True
            and raw.get("criticalMismatch") is False)


def current_request_matches(saved: dict, latest: dict | None) -> bool:
    """Reject stale recipe versions and style references before approval."""
    return (
        isinstance(latest, dict)
        and isinstance(saved.get("contentVersion"), int)
        and saved.get("contentVersion") == latest.get("contentVersion")
        and bool(saved.get("itemFingerprint"))
        and saved.get("itemFingerprint") == latest.get("itemFingerprint")
        and saved.get("requestFingerprint") == latest.get("requestFingerprint")
        and saved.get("styleReferenceFingerprint") == latest.get("styleReferenceFingerprint")
        and saved.get("domainReview") in ("SOURCE_GROUNDED_PILOT", "SOURCE_GROUNDED_REWORK")
        and latest.get("domainReview") in ("SOURCE_GROUNDED_PILOT", "SOURCE_GROUNDED_REWORK")
    )


def make_contact_sheets(rows: list[dict], images: Path, target: Path,
                        chunk_size: int = 50) -> list[str]:
    """One or more 50-asset contact sheets; no generated images claimed."""
    if not rows:
        return []
    from PIL import Image, ImageDraw, ImageOps
    target.mkdir(parents=True, exist_ok=True)
    sheets = []
    for pos in range(0, len(rows), chunk_size):
        subset = rows[pos:pos + chunk_size]
        cols, width, height = 5, 245, 270
        canvas = Image.new("RGB", (cols * width, ((len(subset) + 4) // 5) * height), "white")
        draw = ImageDraw.Draw(canvas)
        for i, row in enumerate(subset):
            path = images / (row["id"] + ".jpg")
            with Image.open(path) as opened:
                thumb = ImageOps.contain(opened.convert("RGB"), (220, 220))
            x, y = (i % 5) * width, (i // 5) * height
            canvas.paste(thumb, (x + (220 - thumb.width) // 2, y + 4))
            draw.text((x + 5, y + 230), row["id"], fill="black")
            draw.text((x + 5, y + 246), row["state"][:28], fill="black")
        name = f"contact_sheet_{pos // chunk_size + 1:02d}.jpg"
        canvas.save(target / name, "JPEG", quality=83, optimize=True)
        sheets.append(str(target / name))
    return sheets


def run(plan: dict, candidate_dir: Path, evidence: dict, root: Path,
        report_path: Path, contact_dir: Path | None, do_import: bool) -> dict:
    if plan.get("engine") != "visual_batch_engine" or plan.get("adapterId") != "cooking_anime_v1":
        raise ValueError("unexpected visual request plan")
    requests = plan.get("requests")
    if not isinstance(requests, list) or len({r.get("id") for r in requests}) != len(requests):
        raise ValueError("duplicate or invalid visual requests")
    reference_ids = set(json.loads((root / "authoring/artwork/style_policy.json").read_text())["referenceIds"])
    manifests = root / "authoring/assets/manifest.json"
    manifest = json.loads(manifests.read_text(encoding="utf-8"))
    by_recipe = {a["recipeId"] for a in manifest["assets"]}
    visual_decisions = evidence.get("reviews", {}) if isinstance(evidence, dict) else {}
    if not isinstance(visual_decisions, dict):
        raise ValueError("reviews must be object by canonical ID")
    decisions, images_to_preview, imported, edits = [], [], [], []
    live_requests = None  # resolved once per batch, only if an approved candidate exists
    for req in requests:
        rid = req["id"]
        if not ID.fullmatch(rid):
            raise ValueError("unsafe image ID")
        p = candidate_dir / (rid + ".jpg")
        provided = visual_decisions.get(rid)
        state = review_candidate(p, req, plan["assetPolicy"], provided)
        status = state["state"]
        if status != "NOT_GENERATED" and status != "REJECT_TECHNICAL":
            images_to_preview.append({"id": rid, "state": status})
        decision = {"id": rid, "status": status, "candidateExists": p.is_file()}
        if do_import and status == "VISUAL_CANDIDATE_PASS_NOT_APPROVED":
            approved = safe_review_evidence(provided, state["sha256"], req, reference_ids)
            if live_requests is None:
                live = current_cooking_plan(root, pilot_only=False)
                live_requests = {v["id"]: v for v in live["requests"]}
            current = live_requests.get(rid)
            if not current_request_matches(req, current):
                decision["import"] = "HOLD_STALE_SOURCE_PLAN_OR_DOMAIN_REVIEW"
            elif not approved or rid in by_recipe:
                decision["import"] = "HOLD_EXPLICIT_APPROVAL_OR_DUPLICATE"
            else:
                recipe_path = root / ("authoring/recipes/" + rid + ".json")
                recipe = json.loads(recipe_path.read_text(encoding="utf-8"))
                if (recipe.get("id") != rid
                        or recipe.get("contentVersion") != req.get("contentVersion")
                        or recipe.get("imageAssetId") is not None):
                    decision["import"] = "HOLD_RECIPE_OR_EXISTING_IMAGE"
                else:
                    asset_id = rid + "_artwork"
                    sha = state["sha256"]
                    recipe["imageAssetId"] = asset_id
                    a = {"id": asset_id,
                         "path": "assets/recipe_artwork/" + rid + ".jpg",
                         "rights": "original", "recipeId": rid,
                         "semanticReview": {
                             "status": "approved",
                             "reviewedContentVersion": recipe["contentVersion"],
                             "reviewedAt": provided["reviewedAt"],
                             "note": provided["note"]},
                         "styleReview": {
                             "status": "approved", "guideVersion": "CA-ART-v1",
                             "reviewedContentVersion": recipe["contentVersion"],
                             "referenceIds": provided["referenceIds"],
                             "imageSha256": sha,
                             "reviewedAt": provided["reviewedAt"],
                             "note": provided["note"]}}
                    edits.append((rid, p, recipe_path, recipe, a))
                    by_recipe.add(rid)
                    decision["import"] = "APPROVED_FOR_EXPLICIT_IMPORT"
        decisions.append(decision)
    if do_import and edits:
        # Validate all destinations before touching the canonical source.
        for rid, src, recipe_path, recipe, asset in edits:
            dest = root / asset["path"]
            if dest.exists():
                raise FileExistsError("refusing to overwrite artwork " + str(dest))
        for rid, src, recipe_path, recipe, asset in edits:
            dest = root / asset["path"]
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dest)
            if hashlib.sha256(dest.read_bytes()).hexdigest() != asset["styleReview"]["imageSha256"]:
                dest.unlink(missing_ok=True)
                raise ValueError("candidate bytes changed during import: " + rid)
            write(recipe_path, recipe)
            manifest["assets"].append(asset)
            imported.append(rid)
        manifest["assets"].sort(key=lambda a: a["recipeId"])
        write(manifests, manifest)
    sheets = make_contact_sheets(images_to_preview, candidate_dir, contact_dir) if contact_dir else []
    report = {
        "schemaVersion": 1, "planCount": len(requests), "candidateImages": len(images_to_preview),
        "importedIntoAuthoring": len(imported), "importedIds": imported,
        "humanCertification": False,
        "runtimeCompiled": False, "generatorConnected": False,
        "contactSheets": sheets, "decisions": decisions,
    }
    write(report_path, report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--candidate-dir", type=Path, required=True)
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--contact-dir", type=Path)
    parser.add_argument("--import-approved", action="store_true")
    args = parser.parse_args()
    evidence = json.loads(args.evidence.read_text(encoding="utf-8")) if args.evidence else {}
    report = run(json.loads(args.plan.read_text(encoding="utf-8")), args.candidate_dir,
                 evidence, args.root, args.report, args.contact_dir, args.import_approved)
    print("FASTTRACK_IMAGE_BATCH_RESULT", json.dumps({
        k: report[k] for k in ("planCount", "candidateImages", "importedIntoAuthoring")
    }))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Read-only Cooking Anime source adapter for App Factory Fast Track 4.1.

No recipe modifications, generated catalog writes, public claims or model calls.
The existing culinary/similarity/localized F3G/F3L gates remain authoritative.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
LANGS = ("en", "it", "es", "fr", "de", "pt")
CORE = ROOT / "build/fasttrack4_core/capability/fasttrack4"


def adapt(path: Path, root: Path = ROOT) -> dict:
    item = json.loads(path.read_text(encoding="utf-8"))
    rid = item.get("id")
    if not isinstance(rid, str) or path.stem != rid:
        raise ValueError(f"{path}: canonical identity/path mismatch")
    if item.get("authoringVersion") != 1:
        raise ValueError(f"{rid}: unsupported authoring version")
    locales = item.get("locales")
    if not isinstance(locales, dict):
        raise ValueError(f"{rid}: locales missing")
    # Full content of each localized object; preserve per-step/ingredient
    # granularity for the central generic fingerprint without altering authoring.
    facts = {k: v for k, v in item.items() if k not in ("locales", "status")}
    origin = item.get("contentOrigin")
    return {
        "id": rid,
        "status": "REVIEWED" if item.get("status") == "published" else "DRAFT",
        "approvedForRuntime": False,
        "canonical": facts,
        "sources": [{"ref": path.relative_to(root).as_posix()}],
        "rights": {"contentOrigin": origin, "sourceNote": item.get("sourceNote"),
                   "artworkPolicy": "EXISTING_COOKING_ANIME_RIGHTS_GATE_REQUIRED"},
        "sourceRevision": item.get("contentVersion"),
        "locales": {lang: locales.get(lang) for lang in LANGS}
    }


def records(root: Path = ROOT) -> list[dict]:
    directory = root / "authoring/recipes"
    files = sorted(directory.glob("recipe_*.json"))
    if not files:
        raise ValueError("No versioned source recipes found")
    return [adapt(path, root) for path in files]


def run(root: Path = ROOT, engine_dir: Path = CORE,
        previous: Path | None = None, out: Path | None = None) -> dict:
    sys.path.insert(0, str(engine_dir))
    from fasttrack4_engine import inventory, plan, stage, canonical
    current = inventory(records(root))
    older = json.loads(previous.read_text(encoding="utf-8"))["inventory"] if previous else None
    diff = plan(older, current)
    destination = out or root / "build/fasttrack4_recipes"
    destination.mkdir(parents=True, exist_ok=True)
    (destination / "report.json").write_bytes(canonical({
        "app": "CookingAnime", "mode": "SOURCE_ONLY_NO_PUBLISH",
        "inventory": current, "plan": diff,
        "existingCulinaryGatesBypassed": False,
        "existingSimilarityGateBypassed": False,
        "recipeRuntimeModified": False,
        "localModelInferencePerformed": False
    }) + b"\n")
    stage(diff, destination / "cohorts")
    print("COOKING_FASTTRACK4", json.dumps({
        "validRecipes": current["valid"], "held": current["heldCount"],
        "affectedLocales": len(diff["affected"]), "reused": diff["reused"],
        "runtimeChanged": False
    }, sort_keys=True))
    return {"inventory": current, "plan": diff}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--engine-dir", type=Path, default=CORE)
    parser.add_argument("--previous", type=Path)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    run(args.root.resolve(), args.engine_dir.resolve(), args.previous, args.out)


if __name__ == "__main__":
    main()

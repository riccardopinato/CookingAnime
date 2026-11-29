#!/usr/bin/env python3
"""Build a single source-bound Cooking Anime recipe archive from canonical files.

A collection/export only: never generate invented recipes, change cooking
instructions, certify a translation or publish a catalog revision.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LANGS = ("it", "en", "es", "fr", "de", "pt")
DEFAULT_OUTPUT = ROOT / "build" / "fast_track" / "cooking_anime_master_recipes_162.json"


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def create_archive(root: Path = ROOT):
    manifest = load(root / "assets/catalog/manifest.json")
    catalog = load(root / "assets/catalog/recipes.json")
    canonical = catalog["recipes"]
    ids = [r["id"] for r in canonical]
    if len(ids) != len(set(ids)) or len(ids) != 162:
        raise ValueError(f"expected exactly 162 distinct canonical recipe IDs: {len(ids)}")
    expected = {f"recipe_{i:06d}" for i in range(1, 163)}
    if set(ids) != expected:
        raise ValueError("canonical recipe ID coverage is incomplete")
    packs = {}
    for locale in LANGS:
        path = root / "assets/catalog/locales" / f"{locale}.json"
        data = load(path)
        if data.get("locale") != locale or set(data.get("recipes", {})) != expected:
            raise ValueError(f"locale not complete or incorrect: {locale}")
        packs[locale] = data["recipes"]
    if set(manifest.get("supportedLocales", [])) != set(LANGS):
        raise ValueError("manifest locale set mismatch")
    originals = load(root / "authoring/f3k_it_hardening_51_162.json")
    source_rows = originals["recipes"]
    if len(source_rows) != 112 or {r["id"] for r in source_rows} != {f"recipe_{i:06d}" for i in range(51, 163)}:
        raise ValueError("Italian source baseline 51-162 identity mismatch")
    source = {r["id"]: r for r in source_rows}
    components = originals.get("reusableComponents", {})
    if not isinstance(components, dict) or not components:
        raise ValueError("Italian source reusable component definitions missing")
    for row in source_rows:
        for ingredient in row["ingredients"]:
            ref = ingredient.get("componentRef")
            if ref is not None and ref not in components:
                raise ValueError(f"unresolved recipe component {row['id']}: {ref}")
    records = []
    for recipe in canonical:
        rid = recipe["id"]
        ingredients = {x["id"] for x in recipe["ingredients"]}
        steps = {x["id"] for x in recipe["steps"]}
        texts = {}
        for locale in LANGS:
            row = packs[locale][rid]
            if set(row.get("ingredientTexts", {})) != ingredients or set(row.get("stepTexts", {})) != steps:
                raise ValueError(f"ingredient/step translation identity mismatch {rid}/{locale}")
            texts[locale] = row
        records.append({
            "id": rid,
            "contentVersion": recipe["contentVersion"],
            "canonical": recipe,
            "sourceLocale": "it",
            "sourceItalianF3k": source.get(rid),
            "locales": texts,
            "translationReviewState": "EXISTING_RUNTIME_TEXT_NOT_NEWLY_CERTIFIED",
            "origin": f"authoring/recipes/{rid}.json",
        })
    fingerprint = hashlib.sha256(json.dumps({"recipes": records, "reusableComponents": components}, ensure_ascii=False, sort_keys=True,
        separators=(",", ":")).encode("utf-8")).hexdigest()
    return {
        "schemaVersion": 1,
        "mode": "COOKING_ANIME_SINGLE_CUMULATIVE_RECIPE_ARCHIVE",
        "catalogVersion": manifest["catalogVersion"],
        "recipeCount": len(records),
        "localeCount": len(LANGS),
        "localeRecords": len(records) * len(LANGS),
        "sourceItalianF3kCount": len(source),
        "reusableComponentCount": len(components),
        "reusableComponents": components,
        "source": "Existing committed canonical recipe and six runtime locale files",
        "semanticReviewCertifiedByThisExport": False,
        "runtimeModifiedByThisExport": False,
        "sourceFingerprintSha256": fingerprint,
        "recipes": records,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    archive = create_archive()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(archive, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("COOKING_ANIME_CUMULATIVE_ARCHIVE", json.dumps({
        "recipes": archive["recipeCount"],
        "locales": archive["localeCount"],
        "localeRecords": archive["localeRecords"],
        "sourceItalianF3k": archive["sourceItalianF3kCount"],
        "components": archive["reusableComponentCount"],
        "output": str(args.output),
    }))


if __name__ == "__main__":
    main()

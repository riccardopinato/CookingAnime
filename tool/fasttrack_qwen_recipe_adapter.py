#!/usr/bin/env python3
"""Read-only Cooking Anime adapter for the shared offline Qwen Fast Track engine.

Only the already-authorized 112 recipes (51..162). Italian source paragraphs
and factual ingredient/timing fields become evidence; no new recipes, ingredients,
source claims, translations, or runtime changes are made by this tool.
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MIN_ID, MAX_ID = 51, 162

def build_record(path):
    item = json.loads(path.read_text(encoding="utf-8"))
    oid = path.stem
    if item.get("id") != oid:
        raise ValueError(f"{path}: ID mismatch")
    italian = item.get("locales", {}).get("it", {})
    if not isinstance(italian, dict) or not italian:
        raise ValueError(f"{oid}: no Italian source")
    method = italian.get("steps") or italian.get("method")
    # Authoring uses step IDs + per-locale step text; don't assume a shape
    # without checking it. Preserve all Italian editorial context as JSON.
    evidence = json.dumps({
        "title": italian.get("title"),
        "description": italian.get("description"),
        "steps": method,
        "ingredientDescriptions": italian.get("ingredients"),
        "sourceIngredientQuantities": item.get("ingredients"),
        "sourceStepTimers": item.get("steps"),
        "prepMinutes": item.get("prepMinutes"),
        "cookMinutes": item.get("cookMinutes"),
        "servings": item.get("servings"),
        "sourceNote": item.get("sourceNote"),
    }, ensure_ascii=False, sort_keys=True)
    if len(evidence) < 70:
        raise ValueError(f"{oid}: insufficient source facts")
    return {
        "id": oid,
        "sourceLocale": "it",
        "task": "Redigi una bozza editoriale italiana chiara e fedele agli ingredienti, alle quantità, alle cotture e ai passaggi forniti; non aggiungere ingredienti, affermazioni su episodi anime né modificare parametri di sicurezza alimentare. La bozza non va pubblicata direttamente.",
        "evidence": [{
            "url": "https://github.com/riccardopinato/CookingAnime/blob/main/authoring/recipes/" + oid + ".json",
            "text": evidence
        }]
    }

def build(root=ROOT):
    records=[]
    for number in range(MIN_ID,MAX_ID+1):
        path = root / "authoring" / "recipes" / f"recipe_{number:06d}.json"
        if not path.is_file():
            raise ValueError(f"missing existing recipe: {path}")
        records.append(build_record(path))
    assert len(records)==112
    assert len({r["id"] for r in records})==112
    return {"schemaVersion":1,"app":"CookingAnime","mode":"READ_ONLY_QWEN_INPUT_REQUIRES_CULINARY_QA","records":records}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=ROOT/"build"/"fasttrack_qwen_recipe_inventory.json")
    args=parser.parse_args()
    args.out.parent.mkdir(parents=True,exist_ok=True)
    doc=build()
    args.out.write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print("Qwen recipe candidates:",len(doc["records"]),"; no runtime changes")

if __name__=="__main__":
    main()

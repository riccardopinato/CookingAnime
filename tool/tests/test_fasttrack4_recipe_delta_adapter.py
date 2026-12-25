#!/usr/bin/env python3
"""Read-only consumer adapter tests. Core is pinned separately in CI."""
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tool"))
import fasttrack4_recipe_delta_adapter as adapter


class CookingAdapterTests(unittest.TestCase):
    def test_existing_recipe_51_preserves_six_locales_and_quantities(self):
        path = ROOT / "authoring/recipes/recipe_000051.json"
        original = json.loads(path.read_text(encoding="utf-8"))
        adapted = adapter.adapt(path)
        self.assertEqual(adapted["id"], "recipe_000051")
        self.assertEqual(set(adapted["locales"]), set(adapter.LANGS))
        self.assertEqual(adapted["canonical"]["ingredients"], original["ingredients"])
        self.assertEqual(adapted["canonical"]["steps"], original["steps"])
        self.assertFalse(adapted["approvedForRuntime"])

    def test_current_catalog_inventory_162_identities_readonly(self):
        before = (ROOT / "authoring/recipes/recipe_000001.json").read_bytes()
        rows = adapter.records()
        self.assertEqual(len(rows), 162)
        self.assertEqual(len({x["id"] for x in rows}), 162)
        self.assertEqual((ROOT / "authoring/recipes/recipe_000001.json").read_bytes(), before)

    def test_changed_french_step_keeps_other_five(self):
        if not (ROOT / 'build/fasttrack4_core/capability/fasttrack4/fasttrack4_engine.py').is_file():
            self.skipTest('Core module is tested by the separately pinned source-only workflow')
        engine = ROOT / "build/fasttrack4_core/capability/fasttrack4"
        sys.path.insert(0, str(engine))
        from fasttrack4_engine import inventory, plan
        base = adapter.adapt(ROOT / "authoring/recipes/recipe_000051.json")
        changed = copy.deepcopy(base)
        changed["locales"]["fr"]["description"] += " French-only amendment."
        diff = plan(inventory([base]), inventory([changed]))
        self.assertEqual(len(diff["affected"]), 1)
        self.assertEqual(diff["affected"][0]["locale"], "fr")
        self.assertEqual(diff["reused"], 5)

    def test_ingredient_quantity_change_invalidates_all_six(self):
        if not (ROOT / 'build/fasttrack4_core/capability/fasttrack4/fasttrack4_engine.py').is_file():
            self.skipTest('Core module is tested by the separately pinned source-only workflow')
        engine = ROOT / "build/fasttrack4_core/capability/fasttrack4"
        sys.path.insert(0, str(engine))
        from fasttrack4_engine import inventory, plan
        base = adapter.adapt(ROOT / "authoring/recipes/recipe_000051.json")
        changed = copy.deepcopy(base)
        changed["canonical"]["ingredients"][0]["quantity"] = 900
        diff = plan(inventory([base]), inventory([changed]))
        self.assertEqual(len(diff["affected"]), 6)
        self.assertEqual({x["reason"] for x in diff["affected"]},
                         {"FACTS_OR_PROVENANCE_CHANGED"})

    def test_path_mismatch_is_blocked(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "recipe_000002.json"
            path.write_text(json.dumps({"authoringVersion": 1,
                                        "id": "recipe_000001", "locales": {}}))
            with self.assertRaises(ValueError):
                adapter.adapt(path, Path(temp))


if __name__ == "__main__":
    unittest.main()

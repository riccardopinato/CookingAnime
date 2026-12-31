"""Regression checks for Tori Tsukune locale fidelity and food-safety copy."""
from pathlib import Path
import json
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from artwork_style_gate import check_review  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
RID = "recipe_000153"
LOCALES = ("it", "en", "es", "fr", "de", "pt")

def load(relative):
    return json.loads((ROOT / relative).read_text(encoding="utf-8"))

class TsukuneQualityTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.author = load(f"authoring/recipes/{RID}.json")
        cls.canonical = next(x for x in load("assets/catalog/recipes.json")["recipes"]
                             if x["id"] == RID)

    def test_version_and_ingredient_identity(self):
        self.assertGreaterEqual(self.author["contentVersion"], 6)
        self.assertEqual(self.canonical["contentVersion"], self.author["contentVersion"])
        self.assertEqual(
            [(x["id"],x["quantity"],x["unit"]) for x in self.canonical["ingredients"]],
            [(x["id"],x["quantity"],x["unit"]) for x in self.author["ingredients"]])
        self.assertEqual(self.author["imageAssetId"], f"{RID}_artwork")

    def test_completed_artwork_links_and_reviews(self):
        manifest = load("authoring/assets/manifest.json")["assets"]
        catalog = load("assets/catalog/recipes.json")["recipes"]
        policy = load("authoring/artwork/style_policy.json")
        self.assertEqual(policy["guideVersion"], "CA-ART-v1")
        self.assertGreaterEqual(policy["minimumReferencesPerReview"], 3)
        for rid in (RID, "recipe_000155"):
            with self.subTest(recipe=rid):
                author = load(f"authoring/recipes/{rid}.json")
                asset_id = f"{rid}_artwork"
                path = f"assets/recipe_artwork/{rid}.jpg"
                self.assertEqual(author["id"], rid)
                self.assertEqual(author["imageAssetId"], asset_id)
                runtime = [row for row in catalog if row["id"] == rid]
                self.assertEqual(len(runtime), 1)
                self.assertEqual(runtime[0]["contentVersion"], author["contentVersion"])
                self.assertEqual(runtime[0]["imageAsset"], path)
                self.assertEqual(sum(row.get("imageAsset") == path for row in catalog), 1)
                matches = [row for row in manifest if row["id"] == asset_id
                           or row["recipeId"] == rid or row["path"] == path]
                self.assertEqual(len(matches), 1)
                asset = matches[0]
                self.assertEqual((asset["id"], asset["recipeId"], asset["path"]),
                                 (asset_id, rid, path))
                self.assertEqual(asset["rights"], "original")
                self.assertEqual(asset["semanticReview"]["status"], "approved")
                self.assertEqual(asset["semanticReview"]["reviewedContentVersion"],
                                 author["contentVersion"])
                refs = asset["styleReview"]["referenceIds"]
                self.assertEqual(len(refs), len(set(refs)))
                self.assertEqual(check_review(asset, policy, source=(ROOT / path).read_bytes(),
                                              content_version=author["contentVersion"]), [])

    def test_all_six_locales_match_authoring(self):
        terms = {"it": "cipollotti", "en": "spring onions", "es": "cebolletas",
                 "fr": "cébettes", "de": "Frühlingszwiebeln",
                 "pt": "cebolas de rama"}
        for locale in LOCALES:
            with self.subTest(locale=locale):
                loc = self.author["locales"][locale]
                runtime = load(f"assets/catalog/locales/{locale}.json")["recipes"][RID]
                self.assertEqual(runtime["description"], loc["description"])
                self.assertEqual(runtime["ingredientTexts"], loc["ingredients"])
                self.assertEqual(runtime["stepTexts"], loc["steps"])
                self.assertIn(terms[locale].lower(),
                    loc["ingredients"]["cipollotto_tritati_finemente"]["name"].lower())
                self.assertIn("74", loc["description"])
                self.assertIn("74", loc["steps"]["step_6"])
                self.assertRegex(loc["description"].lower(), r"past(?:eur|oriz)")
                self.assertRegex(loc["steps"]["step_6"].lower(), r"past(?:eur|oriz)")
                self.assertNotIn("intingol", loc["description"].lower())
                self.assertNotIn("esmalte rasgado", loc["description"].lower())
                self.assertNotIn("intillo-eisel", loc["description"].lower())

if __name__ == "__main__":
    unittest.main()

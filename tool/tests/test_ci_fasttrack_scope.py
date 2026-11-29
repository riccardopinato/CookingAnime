from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from ci_fasttrack_scope import classify


class TestCIClassification(unittest.TestCase):
    def test_text_source_without_build(self):
        self.assertEqual(classify(["authoring/recipes/recipe_000153.json",
                                   "assets/catalog/locales/en.json"]), "CONTENT")

    def test_image_changes_without_build(self):
        self.assertEqual(classify(["assets/recipe_artwork/recipe_000153.jpg",
                                   "authoring/assets/manifest.json"]), "IMAGE")

    def test_code_or_workflow_is_full(self):
        self.assertEqual(classify(["lib/main.dart", "authoring/recipes/recipe_000153.json"]), "FULL")
        self.assertEqual(classify([".github/workflows/dev-checks.yml"]), "FULL")

    def test_bad_diff_is_full(self):
        self.assertEqual(classify([]), "FULL")
        self.assertEqual(classify(["authoring/recipes/recipe_000001.json"] * 2), "FULL")
        self.assertEqual(classify(["../assets/catalog/recipes.json"]), "FULL")
        self.assertEqual(classify(["authoring/recipes/not-recipe.json"]), "FULL")


if __name__ == "__main__":
    unittest.main()

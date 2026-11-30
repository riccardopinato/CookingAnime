#!/usr/bin/env python3
"""Offline adapter contract checks; no LLM package required."""
import importlib.util
import tempfile
import json
import unittest
from pathlib import Path
from unittest.mock import patch

SCRIPT=Path(__file__).resolve().parents[2]/"tool"/"fasttrack_qwen_recipe_adapter.py"
spec=importlib.util.spec_from_file_location("recipe_adapter",SCRIPT)
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class RecipeAdapterTests(unittest.TestCase):
    def test_exact_backlog_112_read_only(self):
        doc=m.build()
        ids=[r["id"] for r in doc["records"]]
        self.assertEqual(len(ids),112)
        self.assertEqual(ids[0],"recipe_000051")
        self.assertEqual(ids[-1],"recipe_000162")
        self.assertEqual(len(ids),len(set(ids)))
        self.assertTrue(all(r["sourceLocale"]=="it" for r in doc["records"]))
        self.assertTrue(all(r["evidence"][0]["url"].startswith("https://") for r in doc["records"]))
    def test_mismatch_and_missing_source_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            p=root/"authoring"/"recipes"/"recipe_000051.json"
            p.parent.mkdir(parents=True)
            p.write_text(json.dumps({"id":"bad","locales":{"it":{"title":"Test"}}}))
            with self.assertRaises(ValueError):
                m.build_record(p)
            with self.assertRaises(ValueError):
                m.build(root)
if __name__=="__main__":
    unittest.main()

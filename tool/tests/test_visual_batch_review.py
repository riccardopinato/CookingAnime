from __future__ import annotations

import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import visual_batch_review as r


class BatchImageTests(unittest.TestCase):
    def test_stale_content_version_or_missing_domain_gate_rejected(self):
        old = {"contentVersion": 6, "itemFingerprint": "item-6",
               "requestFingerprint": "request-6", "styleReferenceFingerprint": "style",
               "domainReview": "SOURCE_GROUNDED_PILOT"}
        latest = dict(old, contentVersion=7, itemFingerprint="item-7",
                      requestFingerprint="request-7")
        self.assertFalse(r.current_request_matches(old, latest))
        self.assertFalse(r.current_request_matches(dict(old, domainReview=None), old))
        self.assertTrue(r.current_request_matches(old, old))

    def test_no_candidate_is_not_generated(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "authoring/artwork").mkdir(parents=True)
            (root / "authoring/assets").mkdir(parents=True)
            (root / "authoring/artwork/style_policy.json").write_text(
                json.dumps({"referenceIds": ["a", "b", "c"]}))
            (root / "authoring/assets/manifest.json").write_text(
                json.dumps({"assets": [], "policy": {}}))
            plan = {"engine": "visual_batch_engine", "adapterId": "cooking_anime_v1",
                    "requests": [{"id": "recipe_000153", "requestFingerprint": "x",
                                  "styleReferenceFingerprint": "y"}],
                    "assetPolicy": {"hardMaxBytes": 143360, "minShortEdge": 720,
                                    "maxLongEdge": 960}}
            result = r.run(plan, root / "incoming", {}, root, root / "report.json", None, True)
            self.assertEqual(result["importedIntoAuthoring"], 0)
            self.assertEqual(result["candidateImages"], 0)
            self.assertEqual(result["decisions"][0]["status"], "NOT_GENERATED")

    def test_forged_review_does_not_authorize_import(self):
        req = {"requestFingerprint": "r", "styleReferenceFingerprint": "f"}
        row = {"approveForApp": True, "rights": "original", "mode": "ACTUAL_IMAGE_REVIEW",
               "reviewedAt": "2026-11-29", "note": "Food identity examined against ingredients.",
               "candidateSha256": "bad", "requestFingerprint": "r",
               "styleReferenceFingerprint": "f", "foodIdentityPass": True,
               "stylePass": True, "criticalMismatch": False,
               "referenceIds": ["a", "b", "c"]}
        self.assertFalse(r.safe_review_evidence(row, "correct", req, {"a", "b", "c"}))

    def test_photo_requires_real_review_and_preserves_no_auto_approval(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest('Pillow available in the dedicated visual-staging job')
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            p = root / "recipe_000153.jpg"
            Image.new("RGB", (900, 900), "white").save(p, "JPEG", quality=70)
            req = {"requestFingerprint": "r", "styleReferenceFingerprint": "f",
                   "id": "recipe_000153"}
            from visual_batch_engine import review_candidate
            state = review_candidate(p, req, {
                "hardMaxBytes": 143360, "minShortEdge": 720, "maxLongEdge": 960})
            self.assertEqual(state["state"], "NEEDS_VISION_REVIEW")
            sheets = r.make_contact_sheets(
                [{"id": "recipe_000153", "state": state["state"]}], root,
                root / "sheets", chunk_size=50)
            self.assertEqual(len(sheets), 1)
            self.assertTrue(Path(sheets[0]).exists())


if __name__ == "__main__":
    unittest.main()

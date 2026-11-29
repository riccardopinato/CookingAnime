# Visual Fast Track 2.0 — batch candidate reviews and explicit import

The existing Cooking Anime Visual Batch Engine plans canonical prompts and
verifies the 50 approved real style references. It **does not** generate art;
this pipeline likewise never claims otherwise. Connect an explicitly
authorized image generator separately to write actual JPEG candidates to
`authoring/artwork/candidates/` (or any staging directory).

1. `python3 tool/cooking_visual_adapter.py --all --output build/visual_batch/plan.json`.
   On 2026-11-29 only recipe_000153 and recipe_000155 lacked approved assets.
   Their food-specific positive/negative prompts are now source-bound.
2. Generate actual images with an approved/connected provider. Prefer 25–50
   independent requests per round; do not generate variants automatically.
3. `python3 tool/visual_batch_review.py --plan build/visual_batch/plan.json --candidate-dir authoring/artwork/candidates --contact-dir build/visual_batch/sheets --report build/visual_batch/review.json`.
   This creates <=50-image contact sheets and per-ID technical status;
   no missing files are treated as generated.
4. Actual image review evidence is a JSON object `{"reviews": {"recipe_000153":
   {"candidateSha256":"...", "requestFingerprint":"...",
   "styleReferenceFingerprint":"...", "mode":"ACTUAL_IMAGE_REVIEW",
   "foodIdentityPass":true, "stylePass":true,"criticalMismatch":false,
   "approveForApp":true,"rights":"original",
   "referenceIds":["recipe_000020","recipe_000035","recipe_000050"],
   "reviewedAt":"YYYY-MM-DD","note":"Specific, grounded visual review"}}}`.
   It must match actual image bytes and request.
5. Re-run the tool with `--evidence approved-evidence.json --import-approved`.
   Only candidates with real visual review and explicit import authorization
   are copied to `assets/recipe_artwork/`, registered in the existing
   manifest and linked to their authoring recipe. Never overwrite an existing
   approved asset. Then run the existing `tool/compile_recipe_catalog.py`
   and `tool/validate_recipe_catalog.py` and regular PR checks.

No new image supplier, billing, original-art claim or semantic visual model
is installed. The app's copyright, domain accuracy, source identity and
release gates remain unchanged.

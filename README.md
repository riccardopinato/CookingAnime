# In Cucina con gli Anime

Flutter app for original/adapted editorial recipes inspired by food seen in anime, built as a local-first, multilingual and monetization-ready product.

## Current state

**Combined F4B/F4C QA candidate: v0.11.0+12 (15 December 2026).** Product Bible records 162 runtime recipes across six languages, with 160 version-bound original artworks and two deterministic fallbacks (153, 155). Editorial/translation approval remains separate from catalog presence.

F1/F2 remain the runtime/authoring contracts. The historical F3F twenty-recipe milestone is superseded by later catalog work. F4A is a consent/privacy seam, not live advertising. This QA candidate ports [PR #11](https://github.com/riccardopinato/CookingAnime/pull/11) onto the current source, with debug-Android-only Billing and isolated sandbox entitlement. F4C adds Google Mobile Ads 9.1.0/UMP behind the shared consent and ProductLimits boundary. Both providers are debug Android opt-in only, using sample ad identities; production and Web requests remain disabled. Source integration of #105 and #106 does not transfer CI or provider certification to this candidate. Actual sandbox purchase/restore and physical consent/placement/no-request proof remain required before merge. [PR #99](https://github.com/riccardopinato/CookingAnime/pull/99) is source-only editorial QA, not culinary or Store approval. See the Quick Launch checkpoint in ROADMAP.md.

## Stack

- Flutter / Dart
- Riverpod
- SharedPreferences for small user-owned state
- Flutter gen_l10n: EN / IT / ES / FR / DE / PT
- JSON-only versioned runtime recipe catalog
- JSON-only build-time recipe authoring pipeline
- deterministic duplicate/similarity review
- Material 3 foundation with custom brand tokens
- Android / iOS / Web scaffold generated deterministically

## First setup

```bash
./tool/bootstrap_platforms.sh
flutter pub get
flutter gen-l10n
dart run launcher_icons
flutter run
```

## Recipe authoring

Production records belong in `authoring/recipes/`. Raw copied source material should remain transient and uncommitted.

```bash
python3 tool/compile_recipe_catalog.py --check
python3 tool/review_recipe_similarity.py path/to/candidate.json
python3 tool/build_recipe_preview.py
```

See `docs/RECIPE_AUTHORING_PIPELINE.md`.

## Validation

```bash
python3 tool/validate_structure.py
python3 tool/compile_recipe_catalog.py --check
python3 -m unittest discover -s tool/tests -p 'test_*.py'
python3 tool/validate_recipe_catalog.py
flutter analyze
flutter test
python3 tool/build_recipe_preview.py
flutter build web --release
```

## Product and execution truth

- Product: `docs/PRODUCT_BIBLE.md`
- Roadmap: `ROADMAP.md`
- Architecture: `docs/ARCHITECTURE.md`
- Catalog contract: `docs/RECIPE_CATALOG_CONTRACT.md`
- Authoring pipeline: `docs/RECIPE_AUTHORING_PIPELINE.md`
- Rights/editorial policy: `docs/CONTENT_RIGHTS_POLICY.md`
- Agent contract: `AGENTS.md`
- Golden reuse: `docs/GOLDEN_REUSE_MANIFEST.txt`

Factory baseline: `App-Factory-Core@d6b081c3ba374a580bd25248e6e9efe72f5a318f` (v27 ACTIVE / Golden Index v32). Historical original baseline: Master 26.6 / Index 19.


## Recipe artwork pipeline

F3E stores one optimized JPEG per approved recipe. The same asset is cropped in cards and shown full in recipe detail. Run `python3 tool/build_recipe_artwork_queue.py --missing-only` to prepare a batch; semantic approval is explicit and CI enforces the 140 KiB / 720–960 px asset budget.



## Template Notion — ricerca

[Apri il catalogo di Cooking Anime](docs/TEMPLATE_NOTION/README.md). Riferimenti di design e funzionalità, non template Notion importati né acquisti attivi.

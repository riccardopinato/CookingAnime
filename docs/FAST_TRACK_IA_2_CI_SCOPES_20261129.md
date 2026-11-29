# Cooking Anime — FAST_CONTENT / FAST_IMAGE / FULL_RELEASE

Master: App-Factory-Core `571f864d0fa21c71dce1c925c304900ee2e1e6c2`.

This repository uses a fail-closed changed-file classifier: `tool/ci_fasttrack_scope.py`.
- **CONTENT**: only canonical recipe JSON, generated locale/catalog JSON and authoring catalog. It runs Python structure, kitchen-safety gates, source/runtime compilation parity and existing test suite. Skips Flutter setup, Web build, Android build, Gradle and signing.
- **IMAGE**: accepted asset paths or manifests plus content. Runs the Pillow optimizer/materialization, metadata style/identity, source/runtime checks. Pixel/semantic image review is a separate explicit decision; a technical check cannot approve a picture.
- **FULL**: unknown changed paths, application code, workflow, tooling, assets outside allowlist, manual dispatch, invalid diff, or unreachable base. Existing full Flutter Web + Android + identity remain required.

The required `validate` status remains present in *all* scopes. A fast PASS establishes editorial source consistency only; it is not runtime/Play/physical approval. The existing `materialize-recipe-content` job remains required for content drift and always checks materialized output, but only optimizes JPEG when asset changes occur.

No remote paid AI, hidden automatic recipe mutation, new package, new credential or image approval added.

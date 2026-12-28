# Release Kit v1 — Cooking Anime

**Candidate only · NOT STORE READY · zero verified PASS.**

Factory baseline: `riccardopinato/App-Factory-Core@24971bfc4913d4d9be399c138185fb089e30c970` (Golden Index v32). This repo declaration is based on source `cbd176e0183e1d80f91bc80f22814ca81246da6f`, not a validated production build.

## Project-specific source inputs
- `AGENTS.md`
- `docs/PRODUCT_BIBLE.md`
- `docs/PRIVACY_STORE_CHECKLIST.md`
- `.github/workflows/dev-checks.yml`

## Scope and evidence boundary
Canonical repository is CookingAnime, replacing the redirecting In-Cucina-con-gli-Anime name. The historical source-only profile differs from this combined QA preview. Billing and Mobile Ads SDKs are packaged with debug-only opt-in. The FGS gate conservatively stays open because the previous combined APK declared generic FOREGROUND_SERVICE; no running service is inferred. No live ads, purchases or auth are enabled. Production signing, published privacy, complete privacy inventory, physical QA and Play metadata unverified.

The 14 gate states are provisional declarations, not certification. A conditional NOT_APPLICABLE requires source/SDK/merged-manifest confirmation for the exact release. All ten common gates remain NOT_VERIFIED. Links are null rather than fabricated URLs. Repository-relative documents are evidence pointers, not legal/Store attestation. No user data, app implementation, build, signing, distribution or Play settings were changed.

Validate with the canonical Factory Core script: `python3 /path/to/App-Factory-Core/release-kit/v1/check_manifest.py release-kit/manifest.json`. Expected: structural validity and NOT READY. Before Store promotion recheck merged permissions/SDKs, public privacy/support/deletion destinations, physical behavior, exact signed artifact, Data Safety and Play Console.

## Store paperwork (draft only — 09/12/2026)

- [Data Safety source inventory](../docs/PLAY_DATA_SAFETY_SOURCE_DRAFT.md)
- [Google Play listing copy](../docs/PLAY_LISTING_DRAFT.md)

I puntatori del manifest indirizzano due bozze nuove senza modificare alcun gate; restano da verificare permessi/SDK, privacy pubblica/in-app, diritti ricette e immagini, build firmata, Play Console e test su dispositivo.

## Cycle 07 release paperwork

[Owner handoff and source-bound evidence](OWNER_HANDOFF_C07.md). The profile remains NOT STORE READY; no gate promoted.

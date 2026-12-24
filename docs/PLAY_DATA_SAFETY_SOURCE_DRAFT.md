# Cooking Anime — Data Safety source inventory (draft, NOT VERIFIED)

Snapshot: `main@d9eac7337f977d15827b1593747acf3179e5a6d0` (9 December 2026).
**Not a final legal privacy policy or completed Play Data Safety form.**

## Product facts supported by repository

- Flutter local-first recipe catalog, using bundled versioned JSON assets and recipe artwork. Navigation and cooking features must be confirmed against the exact release artifact.
- `shared_preferences` stores small user-owned state and the local ad-privacy preference. Determine the actual keys, retention, reset, backup and deletion UX before making binding claims.
- The F4A consent seam is fail-closed when unresolved. It is **not** evidence that live UMP or advertising is present.
- The current inspected `pubspec.yaml` contains Riverpod, Flutter localization, SharedPreferences, wakelock and Google Fonts; **F4C QA candidate mounts Google Mobile Ads/UMP; no mounted Play Billing SDK** and no app-account provider is declared in scoped source.
- Google Fonts behavior, any external network loads, embedded/transitive SDKs and generated native manifests require investigation; do not assume completely offline/no shared data until tested.
- All planned advertising, paid Pro features and revenue integrations are future scope and **must not be claimed as active** in Play listings.

## Before Data Safety and Privacy Policy submission

1. Inspect runtime data flows on the exact built AAB (merged Android manifest, SDK dependency report, network traffic, local preferences and file paths), including any font fetches.
2. Record whether diagnostic/identifiers, app activity or external requests are collected or shared by each SDK. Do not copy donor privacy answers.
3. Check native permission disclosures, backup/export/delete behavior and any link opening outside the app.
4. Publish a stable public HTTPS privacy policy naming this specific app/developer and expose it inside the app; verify actual URL before recording it in the manifest.
5. Produce and review final Data Safety, age/target-audience and ad declarations with the account holder only after runtime evidence.
6. Verify all **recipe images and editorial content usage rights**, references to anime/IP and source attribution. Do not imply official affiliation/licensing.
7. Perform physical QA, exact artifact signing and screenshots before submission; current repository uses a generated Flutter native scaffold for development.

## State authority

No user login, live subscription or billing integration evidenced. F4C candidate includes Mobile Ads/UMP SDK with sample identities and debug-only request gate. Audit merged manifest, SDK startup/measurement, identifiers, network and exact AAB before declaring Data Safety; disabled ad requests do not prove absence of SDK processing. The `data_safety` Release Kit gate remains NOT_VERIFIED.

Sources: `README.md`, `pubspec.yaml`, `docs/PRIVACY_STORE_CHECKLIST.md`, `docs/CONTENT_RIGHTS_POLICY.md`.
Google Play policy: https://support.google.com/googleplay/android-developer/answer/9859455

## Cycle 07 reconciliation

Source at `cbd3598992d1e77730c0eaa9dfccbb265206114f` retains the same direct dependency profile, package and version as the preceding source. This is not evidence of the commercial lane: before final answers compare every SDK and permission in the release AAB, font/network requests, system backup and deletion behaviour, and test billing/consent. #107 is still HOLD. See [candidate handoff](../release-kit/OWNER_HANDOFF_C07.md) and the [unpublished privacy draft](../release-kit/privacy-policy-draft.md). Do not change manifest gate states based on these papers.

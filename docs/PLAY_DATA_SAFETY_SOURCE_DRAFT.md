# Cooking Anime — Data Safety source inventory (draft, NOT VERIFIED)

Integration preview: `main@7982d3567c903c24e3ca7b9f1bb181509ef9a016` + commercial QA `89c0ffdec6e6dc99b7c1f7339817c5097da8b709`. HOLD; no current combined artifact.
**Not a final legal privacy policy or completed Play Data Safety form.**

## Product facts supported by repository

- Flutter local-first recipe catalog, using bundled versioned JSON assets and recipe artwork. Navigation and cooking features must be confirmed against the exact release artifact.
- `shared_preferences` stores small user-owned state and the local ad-privacy preference. Determine the actual keys, retention, reset, backup and deletion UX before making binding claims.
- The F4A consent seam is fail-closed when unresolved. It is **not** evidence that live UMP or advertising is present.
- The current inspected `pubspec.yaml` contains Riverpod, Flutter localization, SharedPreferences, wakelock and Google Fonts; **combined F4B/F4C QA candidate mounts in_app_purchase and Google Mobile Ads/UMP**, with debug-only opt-in runtime gates, production disabled and no app-account provider declared in scoped source.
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

No user login, live ads, or subscription evidenced. Both SDKs are packaged; inspect merged manifest, startup/measurement, identifiers, network, exact AAB and transitive SDKs before any declaration. Disabled ad requests do not prove absence of SDK processing. The `data_safety` Release Kit gate remains NOT_VERIFIED.

Sources: `README.md`, `pubspec.yaml`, `docs/PRIVACY_STORE_CHECKLIST.md`, `docs/CONTENT_RIGHTS_POLICY.md`.
Google Play policy: https://support.google.com/googleplay/android-developer/answer/9859455

## Evidence boundaries

The [old combined debug build](https://github.com/riccardopinato/CookingAnime/actions/runs/49789704827/artifacts/16996266460) includes BILLING, AD_ID, Ad Services and generic FOREGROUND_SERVICE. Review FGS on the actual AAB; a manifest entry does not prove a running service. The offline x86-64 emulator job removes the two inherited BILLING and AD_ID permissions only in its generated debug overlay. Its APK still includes SDKs and is not evidence for the combined ARM64 manifest, consent, billing or release.

## Cycle 07 reconciliation

Source at `cbd3598992d1e77730c0eaa9dfccbb265206114f` retains the same direct dependency profile, package and version as the preceding source. This is not evidence of the commercial lane: before final answers compare every SDK and permission in the release AAB, font/network requests, system backup and deletion behaviour, and test billing/consent. #107 is still HOLD. See [candidate handoff](../release-kit/OWNER_HANDOFF_C07.md) and the [unpublished privacy draft](../release-kit/privacy-policy-draft.md). Do not change manifest gate states based on these papers.

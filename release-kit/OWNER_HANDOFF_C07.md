# Cooking Anime — Cycle 07 release candidate handoff

**Store submission blocked.** Source `cbd3598992d1e77730c0eaa9dfccbb265206114f`; version 0.10.0 / code 10; expected package `com.riccardopinato.animekitchen`. This is source evidence, not a verified Play AAB. #108 editorial is integrated; #107 commercial HOLD remains unchanged. Do not submit the source-only profile as a substitute for the approved commercial release.

| Asset | Reference | Remaining |
|---|---|---|
| Six locale listings | [Play draft](../docs/PLAY_LISTING_DRAFT.md) | Final approval and exact artifact language check |
| Privacy policy | [Unpublished source-only draft](privacy-policy-draft.md) | Controller contact, public HTML URL, in-app link, exact commercial data review |
| Data Safety | [Source evidence](../docs/PLAY_DATA_SAFETY_SOURCE_DRAFT.md) | Inventory exact signed AAB, SDK consent/network/backup; owner attestation |
| Icon | [512×512 PNG candidate](play-icon.png) ([existing product source](../assets/branding/anime_kitchen_icon.svg)) | Publisher sign-off and Console validation |
| Feature graphic | [1024×500 opaque RGB JPEG](play-feature-graphic.jpg) ([editable source](play-feature-graphic.svg)) | Visual approval |
| Authentic emulator evidence | [Catalog and real recipe in two processes](https://github.com/riccardopinato/CookingAnime/actions/runs/49947690178/artifacts/17066619683) | [EN catalog](screenshots/en/01-catalog.jpg) and [EN recipe](screenshots/en/02-recipe.jpg) are actual emulator captures; review third-party title references and recapture against the final candidate if different; add IT and other locale sets where useful |

Category candidate: **Food & Drink**. Complete the IARC questionnaire from shipped content; do not preselect an age rating or a children-directed audience. Final Ads declaration follows actual SDK requests in the approved AAB, not the no-SDK source profile. Retain original monetization decisions.

## Play release notes draft

- EN: Explore anime-inspired recipes, follow guided cooking steps and build a shopping list.
- IT: Esplora ricette ispirate agli anime, cucina passo passo e prepara la lista della spesa.
- ES: Explora recetas inspiradas en el anime, cocina paso a paso y crea tu lista de la compra.
- FR: Explorez des recettes inspirées des anime, cuisinez étape par étape et préparez votre liste de courses.
- DE: Entdecke Anime-inspirierte Rezepte, koche Schritt für Schritt und erstelle Einkaufslisten.
- PT: Explore receitas inspiradas em anime, cozinhe passo a passo e monte sua lista de compras.

## Single owner session (when authorized)

1. Confirm existing Play record/package, highest uploaded code, upload-certificate continuity, privacy/support URLs and country availability. Do not replace keys. Verify target SDK from generated manifest and Play requirements; capture AAB/APK SHA-256, signer, ABI, R8/DEX evidence and main SHA before distribution.
2. On one physical Android device using a disposable fixture/ad test account where approved: fresh launch offline, catalog and French/Italian/English switching, recipe detail, pin a favourite, servings 2→4, shopping aggregation, timed step plus background/resume and force-reopen. Confirm the timer is not marketed as a background alarm. Capture real portrait screenshots of catalog, guided cooking and shopping on this candidate.
3. Separate commercial gate: resolve UMP first; denied/unresolved and airplane mode must leave cooking available, premium must issue no ad request, approved test Billing account alone can exercise purchase/restore/failure and offline continuity. No real-money transaction in QA.
4. Compare native permissions/backups/network with draft; confirm rights/evidence for artwork and editorial contents, publisher privacy/support URLs, Data Safety, ads, audience, category and IARC. If the account requires closed testing, confirm the Console prerequisite and use app-specific opt-in. This kit is neither an upload, publication nor production authority.

Official references: [assets](https://support.google.com/googleplay/android-developer/answer/9866151), [privacy/app content](https://support.google.com/googleplay/android-developer/answer/9859455), [Data Safety](https://support.google.com/googleplay/android-developer/answer/10787469), [target API](https://support.google.com/googleplay/android-developer/answer/11926878), [testing](https://support.google.com/googleplay/android-developer/answer/14151465).

## Asset provenance

Real screenshot source: #108 Android acceptance run 49947690178, source `2d2dca079d3cad0e91d2e3fb209c003681f7b059`, same component tree as source merge `cbd3598992d1e77730c0eaa9dfccbb265206114f`; artifact 17066619683, EN API 35 debug emulator. Original `launch.png` and `launch-detail.png` hash-checked against its `navigation.json`, visually inspected, scaled from 1440×3120 to 720×1560 without crop or overlay and encoded as opaque JPEG. Visible third-party title references remain subject to publisher/rights review. Neither image asserts physical-device or signed-release QA.

- Feature JPEG SHA-256 `22e3463f999be376199e037e2b4c664c5c0d6991eb66f0f10b844bbab6fa2da6`.
- Catalog JPEG SHA-256 `6a6167eed04dee653dc68b57be2b1a096ae534ce805d7a80559bf79718291baf`.
- Recipe JPEG SHA-256 `3c50bdfa215b3884b78acfa0252113b32eeb52cd6a047dc8f2c55e39af1976d4`.

- Icon SHA-256 `36bf710f02c01eb4f935f05ea56742e75d8c2b1b0ab209f3f07b7f08966abead`; unaltered source artwork on matching neutral paper fill.

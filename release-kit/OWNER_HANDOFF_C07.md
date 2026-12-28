# Cooking Anime — release candidate handoff (Cycles 07–08)

**Store submission blocked.** Source `cbd3598992d1e77730c0eaa9dfccbb265206114f`; `pubspec` 0.10.0+10 (not the split APK code); expected package `com.riccardopinato.animekitchen`. This is source evidence, not a verified Play AAB. #108 editorial is integrated; #107 commercial HOLD remains unchanged. Do not submit the source-only profile as a substitute for the approved commercial release.

| Asset | Reference | Remaining |
|---|---|---|
| Six locale listings + 24 alt texts | [Play draft](../docs/PLAY_LISTING_DRAFT.md) | Final approval and exact artifact language check |
| Privacy policy | [Unpublished source-only draft](privacy-policy-draft.md) | Controller contact, public HTML URL, in-app policy and exact commercial data review; Settings ad choices are not a [privacy policy](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en) |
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

## Which build proves what?

### Play versionCode reconciliation — 28 December 2026

The documented Play upload ceiling for `com.riccardopinato.animekitchen` is **versionCode 424** (version name `0.10.0`). A subsequent Play candidate must exceed **424**; **425** is the smallest eligible value if the highest uploaded value is unchanged at reservation time. The current source `58f2e3973a6d3033fba7d56aea53993f51054fa1` still declares `0.10.0+10`; that source number and the ephemeral split APK codes below are not the Play versionCode authority. No version was reserved, no source version or signing configuration changed, and no new bundle was uploaded. Confirm the highest uploaded code at actual reservation, and independently qualify continuity with the existing Play upload certificate and approved custody. All rights, editorial, #107 commercial, physical QA and signing/Store gates remain unchanged.

- The [#110 source-only CI](https://github.com/riccardopinato/CookingAnime/actions/runs/49950373312/artifacts/17068509327) for `1486ea36` used test merge `5727f6586544d0a0cc2273cbfcedf888869f0736`. The [workflow](../.github/workflows/dev-checks.yml) passes run number 452 to the split build. The recorded ARM64 APK code is 2452, SHA-256 `d4d833d9a0d0bdf1747cf0b8891599973d9ea356c64f463c9e5626812937a7c1`. Its ephemeral signer is **not** release continuity. Do not select the next Play code from this APK.
- [#107 combined QA](https://github.com/riccardopinato/CookingAnime/actions/runs/49789704827/artifacts/16996266460) is separate. Head `89c0ffdec6e6dc99b7c1f7339817c5097da8b709`, old base `cd1cd34c4507e398565bd2828d8b10efac96ab98`, actual checkout `0e82345443c3fc36529b84c0c78135bbeb46d75c`. [Build log](https://github.com/riccardopinato/CookingAnime/actions/runs/49789704827/job/153393835257): Android ARM64 debug, 0.11.0+12 source, APK SHA-256 `9f474395f44238a91de115f86a71bd51c6936c1599b14b2b579b1cbeacee03a3` (not the ZIP digest). Retention ends 2026-12-30 11:54 UTC per Actions. Neither this artifact nor a standalone Billing/AdMob build certifies a future integrated tree.
- [Recorded Flutter results](https://github.com/riccardopinato/CookingAnime/actions/runs/49789704693/job/153393834726) on that checkout: 5 product limits, 3 consent foundation, 5 ads controller and 7 lifetime purchase tests passed. This includes late initialization, grant/cache, restore, failed acknowledgement retry, cancellation and rejected receipts. Provider doubles do not prove a Play transaction, durable cold restart or real network behaviour.

## Single owner session (when separately authorized)

1. Recheck the documented Play record/package and highest uploaded code at actual version reservation (observed above: 424; next must be greater), then qualify upload-certificate continuity, privacy/support URLs and country availability. Do not replace keys. Verify target SDK from generated manifest and Play requirements; capture AAB/APK SHA-256, signer, ABI, R8/DEX evidence and main SHA before distribution.
2. On one physical Android device using a disposable fixture/ad test account where approved: fresh launch offline, catalog and French/Italian/English switching, recipe detail, pin a favourite, servings 2→4, shopping aggregation, timed step plus background/resume and force-reopen. Confirm the timer is not marketed as a background alarm. Capture real portrait screenshots of catalog, guided cooking and shopping on this candidate.
3. For the commercial session use the combined **#107** artifact only. Its [QA adapter](https://github.com/riccardopinato/CookingAnime/tree/89c0ffdec6e6dc99b7c1f7339817c5097da8b709/lib/core/monetization) requires debug Android, ADS_QA, BILLING_ENABLED and BILLING_SANDBOX (all prefixed `ANIME_KITCHEN_`); one-time non-consumable `remove_ads_lifetime`. Use a spare compatible test device/profile with no user data, exact hash, sample IDs, Play license tester and matching test offer. Stop on signer conflict, missing product, wrong account, absent test-payment label or real instrument. Do not uninstall, erase data, activate any product, upload, spend or click ads. The following test transactions require separate approval even in sandbox.
4. Compare native permissions/backups/network with draft; confirm rights/evidence for artwork and editorial contents, publisher privacy/support URLs, Data Safety, ads, audience, category and IARC. If the account requires closed testing, confirm the Console prerequisite and use app-specific opt-in. This kit is neither an upload, publication nor production authority.

### One account, in order (all physical rows unverified)

| State / action | Required observation |
|---|---|
| Free; offline first launch, then restart online | Recipes, favourites, list and guided cooking remain usable. No banner request while local choice or provider eligibility is unresolved. A failed refresh blocks ads; restart online because this controller refreshes once per instance. |
| Free; allow locally, test consent and privacy options | UMP refresh and form when required. Log actual `canRequestAds`, not a guessed mapping from a consent button. No request on error/false. A missing sample form cannot prove denial or revocation; mark those cases blocked. When required, the privacy entry must work from Settings. Block/reset locally even if UMP permits: zero new requests. |
| Free; both gates allow | Exactly one test slot on Recipes while foreground and current. Check 360 dp, rotate, change tabs and open detail/cooking/settings, background and return. No live ad, stale banner or new load outside the eligible surface. Record ad-load events separately from consent traffic; an empty slot alone is not proof. |
| Free; restore with no purchase, then cancel, decline and delayed-decline test cases | No false ownership or acknowledgement. While pending, no duplicate initiation. Wait for a terminal outcome before continuing. Match SKU and localized Play price; the Settings button shows the price, not proof of store verification. |
| Delayed-approve test instrument, only if authorized | No grant while pending. After valid purchase, persist Lifetime before acknowledgement. No additional content unlock: cooking stays available. Confirm no new ad request, including after an in-flight load, existing slot gone and duplicate delivery harmless. If completion fails, Restore must retry without buying again. |
| Lifetime; force-close and restart offline, then reconnect | Lifetime without banner requests and same local recipe state. QA cache requires a true flag and parseable verification time, only in enabled sandbox; this is not trusted ownership or refund handling. |
| Restore on a second clean test profile, same licensed Play account | Start without a migrated preference cache. Record any automatic redelivery separately. Use Restore, verify a real owned event and renewed ad suppression, repeat without charge. An idle return alone is not proof. If no clean profile or no event evidence, keep restore unverified. |

Record per row: UTC, build/hash/signer, device/OS, test-only confirmation, local choice, UMP result, new ad-load count, store outcome, entitlement before/after, acknowledgement and evidence or blocker. No receipts, payment data, personal identifiers or tokens in the PR. Missing observability = unverified.

**Production remains blocked** on a trusted verifier and revocation/refund handling (the sandbox checks product, status and nonempty fields only), new integrated-tree checks, publisher audience decision, UMP message, approved real IDs, app-ads.txt, SDK/permissions and consent traffic review. Inventory IP-derived location, app interactions, diagnostics and identifiers against the [ads SDK disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure), plus purchase history and verification transfers against the actual signed build. Do not copy the source-only “not applicable” gates to the commercial variant. [UMP](https://developers.google.com/admob/flutter/privacy) · [Billing test instruments](https://developer.android.com/google/play/billing/test).

Official references: [assets](https://support.google.com/googleplay/android-developer/answer/9866151), [privacy/app content](https://support.google.com/googleplay/android-developer/answer/9859455), [Data Safety](https://support.google.com/googleplay/android-developer/answer/10787469), [target API](https://support.google.com/googleplay/android-developer/answer/11926878), [testing](https://support.google.com/googleplay/android-developer/answer/14151465).

## Asset provenance

- The icon and feature graphic trace to the SVGs linked above: bowl, utensils and wordmark, no external image references or third-party anime illustrations visible. The feature SVG declares Georgia/serif, not an embedded font. Preserve the raster export; verify typography and source rights before commercial reuse.
- EN catalog: “A Whisker Away” and “Angel Beats!” appear as filter labels alongside an procedural [hero](../lib/features/recipes/presentation/screens/recipe_list_screen.dart). All six locale resources and [platform branding](../tool/configure_branding.py) show “In Cucina con gli Anime”; the listing now explains the name rather than retouching the screenshot.
- EN detail: “Verified appearance: Howl's Moving Castle” is an editorial reference, not a licence or studio approval. [Recipe 1](../authoring/recipes/recipe_000001.json) is adapted prose, v3; both screenshots show its [food artwork](../assets/recipe_artwork/recipe_000001.jpg), SHA-256 `4176090bdfada558550d4f54509c657fe8f124d79f457d98f0fb2e2e868b3974`. Its [registry](../authoring/assets/manifest.json) entry is original, semantic approval v3. Registry: 160 unique images marked original with approved semantic reviews; 153 and 155 use fallback, not missing Store assets. These records are not a legal clearance.
- Before submission, confirm title references, adaptation rights, artwork chain and [Play IP requirements](https://support.google.com/googleplay/android-developer/answer/9888072) under the [project policy](../docs/CONTENT_RIGHTS_POLICY.md). If references are not cleared, recapture genuine guided-cooking and shopping views without them. Never obscure a reference or simulate a screen. Both 720×1560 screenshots meet basic phone geometry (ratio 2.17, maximum 2.3); they are not a four-shot promotional set. For promotion capture catalog, detail, cooking and shopping at 1080×1920 on the final candidate.

Real screenshot source: #108 Android acceptance run 49947690178, source `2d2dca079d3cad0e91d2e3fb209c003681f7b059`, same component tree as source merge `cbd3598992d1e77730c0eaa9dfccbb265206114f`; artifact 17066619683, EN API 35 debug emulator. Original `launch.png` and `launch-detail.png` hash-checked against its `navigation.json`, visually inspected, scaled from 1440×3120 to 720×1560 without crop or overlay and encoded as opaque JPEG. Visible third-party title references remain subject to publisher/rights review. Neither image asserts physical-device or signed-release QA.

- Feature JPEG SHA-256 `22e3463f999be376199e037e2b4c664c5c0d6991eb66f0f10b844bbab6fa2da6`.
- Catalog JPEG SHA-256 `6a6167eed04dee653dc68b57be2b1a096ae534ce805d7a80559bf79718291baf`.
- Recipe JPEG SHA-256 `3c50bdfa215b3884b78acfa0252113b32eeb52cd6a047dc8f2c55e39af1976d4`.

- Icon SHA-256 `36bf710f02c01eb4f935f05ea56742e75d8c2b1b0ab209f3f07b7f08966abead`; unaltered source artwork on matching neutral paper fill.

# F4C AdMob/UMP QA — 2026-12-15

Factory: App-Factory-Core@d6b081c3ba374a580bd25248e6e9efe72f5a318f, v27 ACTIVE. Golden AdMob is CANDIDATE, not COPY-READY. Donor World-Days@c96cc963f1e1e339bc1fb6012bc16ee10d9919e0; no provider certification transferred.

QA only: flutter build apk --debug --target-platform android-arm64 --dart-define=ANIME_KITCHEN_ADS_QA=true.
Android sample app ID and sample anchored adaptive banner only. Normal debug/release default disabled; Web stub; iOS no requests (sample plist is scaffold metadata, not iOS certification). SDK remains packaged in builds of this candidate; no production upload until exact manifest/SDK/data flow audit and approved production config. No live ads, credentials or automatic publishing. UMP sample app may have no configured form; failure blocks all ad requests, not core. No forced geography or inherited audience treatment.

## Physical acceptance (not executed)
- Fresh QA install on spare/test device; don't uninstall a data-bearing app for a debug signature conflict.
- UMP refresh/form on launch, deny, grant, network/form error and privacy options/revocation. Local ads choice is a separate additional gate.
- Explore only, single large adaptive slot with spacing from controls; portrait/landscape, 360dp, resize, fast navigation and background; no ad on detail/cooking/timer/shopping/favorites/settings.
- No requests when local choice unresolved/blocked, provider unresolved/blocked, or entitled. Combined actual Billing test requires reconciled PR #105 and exact bytes.
- Confirm Test Ad label and no live requests. No ad clicks needed.
- Record SHA, APK hash, version, device and outcome; distinguish SDK/consent/placement/device/provider gates.
- Before any production lane: owner-approved audience and placements, public privacy/support URLs, AdMob published message, production IDs and preflight, app-ads.txt, SDK/data inventory, signed AAB and Play decision.

Official references: https://developers.google.com/admob/flutter/privacy and https://developers.google.com/admob/flutter/banner and https://developers.google.com/admob/flutter/quick-start.

Combined candidate: use the exact combined QA artifact documented in `MONETIZATION_COMBINED_QA.md` for Billing/ads interaction. Standalone AdMob artifact remains a diagnostic only, not combined evidence.

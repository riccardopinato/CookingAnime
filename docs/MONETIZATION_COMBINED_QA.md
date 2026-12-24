# Combined F4B/F4C QA candidate

Version 0.11.0+12; package com.riccardopinato.animekitchen. Main base cd1cd34c4507e398565bd2828d8b10efac96ab98; Billing #105 21ad742b857d9b97e418f4c75186e38ce12e8cbb; AdMob #106 766adf817a632e9a13e25747f61f8f779e25d62e; Factory d6b081c3ba374a580bd25248e6e9efe72f5a318f. Independent branches passed 6/6 CI and Codex review; not transferable to combined bytes. No catalog/recipe/artwork changes. Both original PRs remain open as reference until combined acceptance; no merge or publication now.

## Exact QA artifact

Workflow "Combined monetization QA APK", ARM64 debug, official sample ad IDs only. ANIME_KITCHEN_ADS_QA=true, ANIME_KITCHEN_BILLING_ENABLED=true, ANIME_KITCHEN_BILLING_SANDBOX=true, ANIME_KITCHEN_LIFETIME_PRODUCT_ID=remove_ads_lifetime. All opt-ins default off; production verifier absent, no real ads or production purchase. Standalone AdMob workflow remains an isolated diagnostic.

## Required physical sequence (NOT VERIFIED; owner deferred until home)

1. Record source, APK hash, package/version, device and signer; use spare/test device and preserve existing data. Verify license tester and test payment instrument, never real money.
2. Free state: UMP refresh/form, local allow, verify test banner in Explore; no banner in other tabs, settings, detail/cooking, background. If sample UMP cannot resolve consent, remain fail-closed and record blocker; no bypass.
3. Cancel/pending/error: no entitlement. Purchase via test instrument; verify Lifetime, no new ad requests and removal of existing banner. Repeated delivery and acknowledgement/retry.
4. Offline restart, reinstall/clear only test data, Restore purchase, verify no new ad requests. Revoke privacy choice and verify no request even for free state. Record actual observed requests, not only hidden UI.
5. Before merge: exact-head CI/review + real sandbox purchase/restore and physical combined proof. Production remains separately blocked on trusted verification/revocation/refund contract, UMP message/real IDs, audience decision, exact SDK/data safety and signed Store candidate. No Play uploads or spending authorized.

Automated coverage: actual sandbox grant path updates ProductLimits, existing consent tests use the real entitlement notifier, delayed ad initialization cannot permit a new request after Lifetime grant. Fake providers are not physical/provider evidence.

## Cycle 10 regressions (test providers only)

- Do not display an automatic UMP form over a covered route, another tab, the
  background, or a Lifetime session. Evaluate permission to present after the
  async provider update. When back on Explore, an eligible Free session can
  finish consent using the refreshed information. Fail closed meanwhile;
  Settings still offers the explicit provider privacy control as required.
- Fulfillment and acknowledgement are idempotent per delivered transaction
  within the controller session. Replaying a receipt must not grant again or
  acknowledge twice, and retry after a failed acknowledgement still works.
  Pending, failed, canceled and rejected events never confer an entitlement.
- Guided cooking loads local state without any monetization provider. Start
  after expiry starts a fresh duration; repeated Start cannot extend a running
  timer. Route recreation and persisted step state remain covered.

These are deterministic provider/widget checks, not observations of real UMP
form display or network traffic, actual Play Billing, or on-device purchases.
The exact signed-for-test setup, consent and restore scenarios above remain
owner gates. Production checkout and real ad inventory remain disabled.

Play-specific guard: the [Flutter Android adapter 0.5.5](https://pub.dev/packages/in_app_purchase_android/versions/0.5.5)
relabels the stream from its restore query as restored; native BillingClient
state is still authoritative. Only native PURCHASED can reach the sandbox
verifier as owned. PENDING can be rechecked through Restore without making
a second purchase or granting early, and acknowledgement uses a unique
in-memory transaction key instead of an empty order ID. See
[Google Play pending purchase handling](https://developer.android.com/google/play/billing/integrate#pending).
The SDK-wrapper regression injects synthetic data; it does not call Play.

QA cache v1 is left unchanged on disk but no longer grants Lifetime: older
sandbox builds could save a premature entitlement from a pending restore.
A new eligible sandbox restore writes v2. Recipe state, other preferences,
commercial settings and production entitlement are untouched. Do not clear
app data or uninstall to work around this; restore in the test lane.

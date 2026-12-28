# F4B Billing sandbox proof

F4B code is not considered PASS until one real store sandbox purchase and one restore are observed.

## Fixed app-side configuration

- package: `com.riccardopinato.animekitchen`
- one-time product ID: `remove_ads_lifetime`
- production/default billing: OFF
- sandbox verification: OFF by default
- Web: no-op adapter
- native transport: `in_app_purchase`

The dedicated sandbox APK is built with:

```text
ANIME_KITCHEN_BILLING_ENABLED=true
ANIME_KITCHEN_BILLING_SANDBOX=true
ANIME_KITCHEN_LIFETIME_PRODUCT_ID=remove_ads_lifetime
```

Never ship a production candidate with `ANIME_KITCHEN_BILLING_SANDBOX=true`. Environment configuration is gated to debug Android, both flags default OFF. The sandbox verifier is only a receipt-presence test, not cryptographic or Play server verification. Its cache uses a dedicated QA namespace and is ignored outside the enabled sandbox. Unverified or undelivered purchases must not be acknowledged; do not use real payment instruments. Before production, implement an approved trusted verification/revocation/refund contract and test it separately.

## Google Play Console setup required

- [ ] Create/select the Play Console app with package `com.riccardopinato.animekitchen`.
- [ ] Create a one-time product with ID `remove_ads_lifetime`.
- [ ] Choose the commercial price in Play Console.
- [ ] Activate/publish the one-time product so it can be queried by testers.
- [ ] Add the test Google account under Play Console license testing.
- [ ] Keep the test account signed into Google Play on the Android test device.

Google recommends internal testing for pre-distribution validation. License testers can also sideload debug builds for billing testing when the package matches the Play Console app.

## Evidence required for F4B PASS

On an Android device with Google Play:

1. Install the exact combined CI artifact `cooking-anime-monetization-combined-qa` (see MONETIZATION_COMBINED_QA.md). The historical separate Billing artifact is not the combined candidate.
2. Open Settings -> Remove ads forever.
3. Verify the real store title/price loads.
4. Complete the test purchase.
5. Verify the app reports Lifetime active.
6. Restart the app offline and verify Lifetime remains active from the offline cache.
7. Reinstall/clear app data.
8. Use Restore purchase.
9. Verify Lifetime becomes active again.
10. Record the tested app version, commit SHA and result in the PR.

Expected safety checks:
- cancel does not grant Lifetime;
- delayed offer loading does not erase a purchase/restore result;
- failed acknowledgement after durable sandbox delivery preserves entitlement and exposes Restore to retry completion; verify recovery also after process restart through real store redelivery;
- failed/unverified purchase does not grant Lifetime or acknowledge the transaction;
- sandbox cache is ignored outside sandbox;
- record exact APK SHA-256, source commit, package, version and tester result; no tokens or personal identifiers in evidence;
- Lifetime makes `ProductLimits.canRequestAds` false;
- Web Preview never invokes native billing.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:animekitchen/core/monetization/ads_config.dart';
import 'package:animekitchen/core/monetization/ads_consent_controller.dart';
import 'package:animekitchen/core/monetization/ads_platform_contract.dart';
import 'package:animekitchen/core/monetization/consent.dart';
import 'package:animekitchen/core/monetization/consent_provider.dart';
import 'package:animekitchen/core/monetization/entitlement.dart';
import 'package:animekitchen/core/monetization/entitlement_provider.dart';
import 'package:animekitchen/core/monetization/purchase_config.dart';
import 'package:animekitchen/core/persistence/shared_preferences_provider.dart';

class _FakeAds implements MonetizationPlatform {
  int updates = 0;
  int initializations = 0;
  int forms = 0;
  Completer<void>? delayedUpdate;
  bool allowed = true;
  bool failForm = false;
  Completer<void>? delayedInitialization;
  @override
  bool get supported => true;
  @override
  Future<void> requestConsentInfoUpdate() async { updates++; await delayedUpdate?.future; }
  @override
  Future<String?> loadAndShowConsentFormIfRequired() async {
    forms++;
    return failForm ? 'test error' : null;
  }
  @override
  Future<bool> privacyOptionsRequired() async => true;
  @override
  Future<bool> canRequestAds() async => allowed;
  @override
  Future<void> initializeAds() async {
    initializations++;
    await delayedInitialization?.future;
  }
  @override
  Future<String?> showPrivacyOptionsForm() async {
    allowed = false;
    return null;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> container(_FakeAds fake,
      {bool enabled = true, bool lifetime = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      adsQaEnabledProvider.overrideWithValue(enabled),
      adsPlatformProvider.overrideWithValue(fake),
      purchaseConfigProvider.overrideWithValue(
        const PurchaseRuntimeConfig(
          billingEnabled: true,
          sandboxVerification: true,
          lifetimeProductId: 'remove_ads_lifetime',
        ),
      ),
    ]);
    addTearDown(c.dispose);
    if (lifetime) {
      await c.read(entitlementProvider.notifier).grantVerifiedLifetime(
          verifiedAt: DateTime.utc(2026, 12, 15));
    }
    return c;
  }

  test('default disabled lane never calls provider', () async {
    final fake = _FakeAds();
    final c = await container(fake, enabled: false);
    final controller = c.read(adsConsentControllerProvider.notifier);
    await controller.refresh();
    expect(fake.updates, 0);
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 0);
  });

  test('requires local choice, refresh once, revoke blocks new ads', () async {
    final fake = _FakeAds();
    final c = await container(fake);
    final controller = c.read(adsConsentControllerProvider.notifier);
    await controller.refresh();
    await controller.refresh();
    expect(fake.updates, 1);
    expect(await controller.initializeForRequest(), isFalse);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    expect(await controller.initializeForRequest(), isTrue);
    expect(await controller.initializeForRequest(), isTrue);
    expect(fake.initializations, 1);
    await controller.showPrivacyOptions();
    expect(c.read(productLimitsProvider).canRequestAds, isFalse);
    expect(await controller.initializeForRequest(), isFalse);
  });

  test('explicit local denial overrides an eligible provider', () async {
    final fake = _FakeAds();
    final c = await container(fake);
    final controller = c.read(adsConsentControllerProvider.notifier);
    c.read(consentProvider.notifier).setLocalPreference(
          AdPrivacyPreference.blockAds,
        );

    await controller.refresh();

    expect(c.read(consentProvider).provider.status,
        ConsentProviderStatus.eligible);
    expect(c.read(consentProvider).localPreference,
        AdPrivacyPreference.blockAds);
    expect(c.read(productLimitsProvider).canRequestAds, isFalse);
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 0);
  });

  test('offline consent refresh after restart cannot reuse prior eligibility',
      () async {
    final online = _FakeAds();
    final first = await container(online);
    final firstController = first.read(adsConsentControllerProvider.notifier);
    first.read(consentProvider.notifier).setLocalPreference(
          AdPrivacyPreference.allowAds,
        );
    await firstController.refresh();
    expect(await firstController.initializeForRequest(), isTrue);

    final offline = _FakeAds()..delayedUpdate = Completer<void>();
    final restarted = await container(offline);
    final restartedController =
        restarted.read(adsConsentControllerProvider.notifier);
    expect(restarted.read(consentProvider).localPreference,
        AdPrivacyPreference.allowAds);
    expect(restarted.read(productLimitsProvider).canRequestAds, isFalse);

    final refresh = restartedController.refresh();
    expect(offline.updates, 1);
    offline.delayedUpdate!.completeError(StateError('synthetic offline'));
    await refresh;

    expect(offline.forms, 0);
    expect(restarted.read(consentProvider).provider.status,
        ConsentProviderStatus.blocked);
    expect(restarted.read(productLimitsProvider).canRequestAds, isFalse);
    expect(await restartedController.initializeForRequest(), isFalse);
    expect(offline.initializations, 0);
  });

  test('form error fails closed even when provider reports allowed', () async {
    final fake = _FakeAds()..failForm = true;
    final c = await container(fake);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    final controller = c.read(adsConsentControllerProvider.notifier);
    await controller.refresh();
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 0);
  });

  test('Lifetime grant during initialization closes the request gate',
      () async {
    final fake = _FakeAds()..delayedInitialization = Completer<void>();
    final c = await container(fake);
    final controller = c.read(adsConsentControllerProvider.notifier);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    await controller.refresh();
    expect(c.read(productLimitsProvider).canRequestAds, isTrue);
    final pending = controller.initializeForRequest();
    expect(fake.initializations, 1);
    await c.read(entitlementProvider.notifier).grantVerifiedLifetime(
        verifiedAt: DateTime.utc(2026, 12, 15));
    fake.delayedInitialization!.complete();
    expect(await pending, isFalse);
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(c.read(productLimitsProvider).canRequestAds, isFalse);
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 1);
  });

  test('Lifetime grant while UMP refreshes never presents the form', () async {
    final fake = _FakeAds()..delayedUpdate = Completer<void>();
    final c = await container(fake);
    final controller = c.read(adsConsentControllerProvider.notifier);
    final refresh = controller.refresh();
    expect(fake.updates, 1);
    await c.read(entitlementProvider.notifier).grantVerifiedLifetime(
        verifiedAt: DateTime.utc(2026, 12, 15));
    fake.delayedUpdate!.complete();
    await refresh;
    expect(fake.forms, 0);
    expect(await controller.initializeForRequest(), isFalse);
  });

  test('deferred UMP is fail-closed and presents once on return to Explore',
      () async {
    final fake = _FakeAds()..delayedUpdate = Completer<void>();
    final c = await container(fake);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    final controller = c.read(adsConsentControllerProvider.notifier);
    var canPresent = true;
    final refresh = controller.refresh(canPresent: () => canPresent);
    canPresent = false;
    fake.delayedUpdate!.complete();
    await refresh;
    expect(fake.forms, 0);
    expect(await controller.initializeForRequest(), isFalse);

    canPresent = true;
    await controller.refresh(canPresent: () => canPresent);
    await controller.refresh(canPresent: () => canPresent);
    expect(fake.updates, 1);
    expect(fake.forms, 1);
    expect(await controller.initializeForRequest(), isTrue);
  });

  test('Lifetime cannot initialize ads', () async {
    final fake = _FakeAds();
    final c = await container(fake, lifetime: true);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    final controller = c.read(adsConsentControllerProvider.notifier);
    await controller.refresh();
    // Refresh privacy info even for cached Lifetime; do not show an
    // automatic form or initialize/request an ad.
    expect(fake.updates, 1);
    expect(fake.forms, 0);
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 0);
  });
}

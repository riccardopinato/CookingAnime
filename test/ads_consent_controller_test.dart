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
import 'package:animekitchen/core/persistence/shared_preferences_provider.dart';

class _FakeAds implements MonetizationPlatform {
  int updates = 0;
  int initializations = 0;
  bool allowed = true;
  bool failForm = false;
  @override
  bool get supported => true;
  @override
  Future<void> requestConsentInfoUpdate() async { updates++; }
  @override
  Future<String?> loadAndShowConsentFormIfRequired() async =>
      failForm ? 'test error' : null;
  @override
  Future<bool> privacyOptionsRequired() async => true;
  @override
  Future<bool> canRequestAds() async => allowed;
  @override
  Future<void> initializeAds() async { initializations++; }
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
      if (lifetime)
        entitlementProvider.overrideWithValue(const EntitlementSnapshot(
          plan: AppPlan.lifetime,
          source: EntitlementSource.qaOverride,
          verifiedAt: null,
        )),
    ]);
    addTearDown(c.dispose);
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

  test('Lifetime cannot initialize ads', () async {
    final fake = _FakeAds();
    final c = await container(fake, lifetime: true);
    c.read(consentProvider.notifier).setLocalPreference(
        AdPrivacyPreference.allowAds);
    final controller = c.read(adsConsentControllerProvider.notifier);
    await controller.refresh();
    expect(await controller.initializeForRequest(), isFalse);
    expect(fake.initializations, 0);
  });
}

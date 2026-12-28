import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ads_config.dart';
import 'ads_platform.dart';
import 'ads_platform_contract.dart';
import 'consent.dart';
import 'consent_provider.dart';
import 'entitlement.dart';
import 'entitlement_provider.dart';

final adsPlatformProvider = Provider<MonetizationPlatform>(
  (ref) => createAdsPlatform(),
);

final adsConsentControllerProvider =
    NotifierProvider<AdsConsentController, bool>(AdsConsentController.new);

class AdsConsentController extends Notifier<bool> {
  bool _refreshed = false;
  bool _consentInfoUpdated = false;
  bool _disposed = false;
  Future<void>? _initialization;

  @override
  bool build() {
    ref.onDispose(() => _disposed = true);
    return false;
  }

  bool _mayPresentAutomaticForm(bool Function()? canPresent) =>
      !_disposed &&
      ref.read(entitlementProvider).plan == AppPlan.free &&
      (canPresent?.call() ?? true);

  Future<void> refresh({bool Function()? canPresent}) async {
    if (_refreshed || _disposed ||
        (_consentInfoUpdated && !_mayPresentAutomaticForm(canPresent))) {
      return;
    }
    await _resolve(privacy: false, canPresent: canPresent);
  }

  Future<void> showPrivacyOptions() => _resolve(privacy: true);

  Future<void> _resolve({
    required bool privacy,
    bool Function()? canPresent,
  }) async {
    if (!ref.read(adsQaEnabledProvider) || state) return;
    final platform = ref.read(adsPlatformProvider);
    if (!platform.supported) return;
    if (privacy && !ref.read(consentProvider).provider.privacyOptionsRequired) {
      return;
    }
    state = true;
    final consent = ref.read(consentProvider.notifier);
    var required = ref.read(consentProvider).provider.privacyOptionsRequired;
    // Invalidate all pending ad loads before entering a provider form.
    consent.applyProviderResolution(ProviderConsentSnapshot(
      status: ConsentProviderStatus.blocked,
      source: ConsentProviderSource.qaOverride,
      resolvedAt: DateTime.now().toUtc(),
      privacyOptionsRequired: required,
    ));
    var eligible = false;
    var deferred = false;
    try {
      if (!privacy) {
        if (!_consentInfoUpdated) {
          await platform.requestConsentInfoUpdate();
          _consentInfoUpdated = true;
        }
        if (_disposed) return;
        required = await platform.privacyOptionsRequired();
        // An update can finish after the user opened a recipe, switched tabs,
        // left the app, or became entitled. Never present over that screen.
        if (!_mayPresentAutomaticForm(canPresent)) {
          deferred = true;
          return;
        }
      }
      final error = privacy
          ? await platform.showPrivacyOptionsForm()
          : await platform.loadAndShowConsentFormIfRequired();
      required = await platform.privacyOptionsRequired();
      if (error == null) eligible = await platform.canRequestAds();
    } catch (_) {
      // Fail closed; do not use stale consent or raw provider errors.
    } finally {
      if (!_disposed) {
        if (!privacy) _refreshed = !deferred;
        consent.applyProviderResolution(ProviderConsentSnapshot(
          status: eligible
              ? ConsentProviderStatus.eligible
              : ConsentProviderStatus.blocked,
          source: ConsentProviderSource.qaOverride,
          resolvedAt: DateTime.now().toUtc(),
          privacyOptionsRequired: required,
        ));
        state = false;
      }
    }
  }

  Future<bool> initializeForRequest() async {
    if (!ref.read(adsQaEnabledProvider) ||
        !ref.read(productLimitsProvider).canRequestAds) {
      return false;
    }
    final platform = ref.read(adsPlatformProvider);
    if (!platform.supported) return false;
    try {
      await (_initialization ??= platform.initializeAds());
      return !_disposed && ref.read(productLimitsProvider).canRequestAds;
    } catch (_) {
      _initialization = null;
      return false;
    }
  }
}

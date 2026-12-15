import 'ads_platform_contract.dart';

MonetizationPlatform createAdsPlatform() => const _NoAds();

class _NoAds implements MonetizationPlatform {
  const _NoAds();
  @override
  bool get supported => false;
  @override
  Future<void> requestConsentInfoUpdate() async {}
  @override
  Future<String?> loadAndShowConsentFormIfRequired() async => 'unsupported';
  @override
  Future<bool> privacyOptionsRequired() async => false;
  @override
  Future<bool> canRequestAds() async => false;
  @override
  Future<void> initializeAds() async {}
  @override
  Future<String?> showPrivacyOptionsForm() async => 'unsupported';
}

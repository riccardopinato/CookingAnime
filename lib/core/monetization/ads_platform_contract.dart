abstract interface class MonetizationPlatform {
  bool get supported;

  Future<void> requestConsentInfoUpdate();

  Future<String?> loadAndShowConsentFormIfRequired();

  Future<bool> privacyOptionsRequired();

  Future<bool> canRequestAds();

  Future<void> initializeAds();

  Future<String?> showPrivacyOptionsForm();
}


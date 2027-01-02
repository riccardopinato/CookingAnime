import 'consent.dart';

abstract interface class ConsentRepository {
  ConsentState load();

  void addLocalChangeListener(void Function() listener);

  void removeLocalChangeListener(void Function() listener);

  Future<ConsentState> saveLocalPreference(AdPrivacyPreference preference);

  Future<ConsentState> clearLocalPreference();
}

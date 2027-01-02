import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../persistence/shared_preferences_provider.dart';
import 'consent.dart';
import 'consent_repository.dart';
import 'shared_preferences_consent_repository.dart';

final consentRepositoryProvider = Provider<ConsentRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SharedPreferencesConsentRepository(prefs);
});

class ConsentNotifier extends Notifier<ConsentState> {
  int _generation = 0;

  @override
  ConsentState build() {
    final generation = ++_generation;
    final repository = ref.watch(consentRepositoryProvider);
    void onLocalChanged() {
      if (generation != _generation) return;
      // Read the latest shared state instead of applying an older completion.
      state = repository.load().withProvider(state.provider);
    }
    repository.addLocalChangeListener(onLocalChanged);
    ref.onDispose(() {
      _generation++;
      repository.removeLocalChangeListener(onLocalChanged);
    });
    return repository.load();
  }

  Future<void> setLocalPreference(AdPrivacyPreference preference) async {
    final repository = ref.read(consentRepositoryProvider);
    if (preference == AdPrivacyPreference.unresolved) {
      await repository.clearLocalPreference();
    } else {
      await repository.saveLocalPreference(preference);
    }
  }

  Future<void> resetLocalPreference() =>
      setLocalPreference(AdPrivacyPreference.unresolved);

  void applyProviderResolution(ProviderConsentSnapshot provider) {
    if (provider.source == ConsentProviderSource.none &&
        provider.status != ConsentProviderStatus.unresolved) {
      throw ArgumentError(
        'Resolved consent provider state requires a trusted source.',
      );
    }
    state = state.withProvider(provider);
  }

  void clearProviderResolution() {
    state = state.withProvider(ProviderConsentSnapshot.unresolved);
  }
}

final consentProvider =
    NotifierProvider<ConsentNotifier, ConsentState>(ConsentNotifier.new);

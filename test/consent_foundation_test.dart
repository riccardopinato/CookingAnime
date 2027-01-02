import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:animekitchen/core/monetization/consent.dart';
import 'package:animekitchen/core/monetization/consent_provider.dart';
import 'package:animekitchen/core/monetization/shared_preferences_consent_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('privacy preference defaults to unresolved and fail-closed', () async {
    final prefs = await SharedPreferences.getInstance();
    final repository = SharedPreferencesConsentRepository(prefs);

    final state = repository.load();

    expect(state.localPreference, AdPrivacyPreference.unresolved);
    expect(state.provider.status, ConsentProviderStatus.unresolved);
    expect(state.canRequestAds, isFalse);
  });

  test('local privacy choice persists without provider eligibility', () async {
    final prefs = await SharedPreferences.getInstance();
    final repository = SharedPreferencesConsentRepository(prefs);

    await repository.saveLocalPreference(AdPrivacyPreference.allowAds);

    final state = repository.load();

    expect(state.localPreference, AdPrivacyPreference.allowAds);
    expect(state.localUpdatedAt, isNotNull);
    expect(state.provider.status, ConsentProviderStatus.unresolved);
    expect(state.canRequestAds, isFalse);
  });

  test('clearing the choice returns to unresolved state', () async {
    final prefs = await SharedPreferences.getInstance();
    final repository = SharedPreferencesConsentRepository(prefs);

    await repository.saveLocalPreference(AdPrivacyPreference.blockAds);
    await repository.clearLocalPreference();

    expect(repository.load().localPreference, AdPrivacyPreference.unresolved);
  });
  test('valid legacy choice and time are read without changing legacy storage', () {
    final store = _FakeStore({
      _legacyChoice: 'blockAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    });
    final result = SharedPreferencesConsentRepository.withStore(store).load();
    expect(result.localPreference, AdPrivacyPreference.blockAds);
    expect(result.localUpdatedAt, DateTime.utc(2026, 12, 1, 10));
    expect(result.localStorageStatus, LocalConsentStorageStatus.ready);
    expect(store.disk.keys.toSet(), {_legacyChoice, _legacyTime});
  });

  test('invalid legacy choice/date are not promoted to confirmed consent', () {
    final badChoice = SharedPreferencesConsentRepository.withStore(
      _FakeStore({_legacyChoice: 7}),
    ).load();
    expect(badChoice.localPreference, AdPrivacyPreference.unresolved);
    expect(badChoice.localStorageStatus, LocalConsentStorageStatus.unreadable);
    final badDate = SharedPreferencesConsentRepository.withStore(
      _FakeStore({_legacyChoice: 'allowAds', _legacyTime: 'not-a-date'}),
    ).load();
    expect(badDate.localPreference, AdPrivacyPreference.allowAds);
    expect(badDate.localUpdatedAt, isNull);
    expect(badDate.localStorageStatus, LocalConsentStorageStatus.unreadable);
    expect(badDate.canRequestAds, isFalse);
  });

  test('invalid canonical record never resurrects legacy allow', () {
    final store = _FakeStore({
      _record: '{"version":99}', _legacyChoice: 'allowAds',
      _legacyTime: '2026-12-01T10:00:00.000Z',
    });
    final result = SharedPreferencesConsentRepository.withStore(store).load();
    expect(result.localPreference, AdPrivacyPreference.unresolved);
    expect(result.localStorageStatus, LocalConsentStorageStatus.unreadable);
    expect(store.disk[_legacyChoice], 'allowAds');
  });

  test('canonical preference/time are one record, legacy preserved on save', () async {
    final store = _FakeStore({
      _legacyChoice: 'blockAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    });
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final result = await repo.saveLocalPreference(AdPrivacyPreference.allowAds);
    final payload = jsonDecode(store.disk[_record] as String) as Map<String, dynamic>;
    expect(result.localStorageStatus, LocalConsentStorageStatus.ready);
    expect(payload['preference'], 'allowAds');
    expect(payload['updatedAt'], result.localUpdatedAt!.toIso8601String());
    expect(store.disk[_legacyChoice], 'blockAds');
    expect(repo.load().localPreference, AdPrivacyPreference.allowAds);
    expect(repo.load().canRequestAds, isFalse);
  });

  test('false write with speculative cache returns observed stored choice', () async {
    final store = _FakeStore({
      _legacyChoice: 'blockAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    })..writeMode = _WriteMode.rejected;
    final result = await SharedPreferencesConsentRepository.withStore(store)
        .saveLocalPreference(AdPrivacyPreference.allowAds);
    expect(result.localStorageStatus, LocalConsentStorageStatus.rejected);
    expect(result.localPreference, AdPrivacyPreference.blockAds);
    expect(store.disk.containsKey(_record), isFalse);
    expect(result.canRequestAds, isFalse);
  });

  test('committed-then-throw is detected but not reported as acknowledged', () async {
    final store = _FakeStore({})..writeMode = _WriteMode.committedThenThrows;
    final result = await SharedPreferencesConsentRepository.withStore(store)
        .saveLocalPreference(AdPrivacyPreference.allowAds);
    expect(result.localStorageStatus, LocalConsentStorageStatus.recoveredAfterWriteError);
    expect(result.localPreference, AdPrivacyPreference.allowAds);
    expect(result.canRequestAds, isFalse);
  });

  test('reload failure does not infer a choice from cache', () async {
    final store = _FakeStore({})..reloadFails = true;
    final result = await SharedPreferencesConsentRepository.withStore(store)
        .saveLocalPreference(AdPrivacyPreference.allowAds);
    expect(result.localStorageStatus, LocalConsentStorageStatus.uncertain);
    expect(result.localPreference, AdPrivacyPreference.unresolved);
    // A rebuild must not promote the same store's speculative in-memory cache.
    expect(SharedPreferencesConsentRepository.withStore(store).load().localStorageStatus,
        LocalConsentStorageStatus.uncertain);
  });

  test('committed-then-false is read back but acknowledgement remains unconfirmed', () async {
    final store = _FakeStore({})..writeMode = _WriteMode.committedThenFalse;
    final result = await SharedPreferencesConsentRepository.withStore(store)
        .saveLocalPreference(AdPrivacyPreference.blockAds);
    expect(result.localStorageStatus, LocalConsentStorageStatus.recoveredAfterWriteError);
    expect(result.localPreference, AdPrivacyPreference.blockAds);
    expect(result.canRequestAds, isFalse);
  });

  test('partial reset remains unset on restart and retry removes legacy keys', () async {
    final store = _FakeStore({
      _legacyChoice: 'allowAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    })..rejectRemoval = _legacyChoice;
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final result = await repo.clearLocalPreference();
    expect(result.localPreference, AdPrivacyPreference.unresolved);
    expect(result.localStorageStatus, LocalConsentStorageStatus.cleanupIncomplete);
    final restartedStore = _FakeStore(Map<String, Object>.from(store.disk));
    final restarted = SharedPreferencesConsentRepository.withStore(restartedStore);
    expect(restarted.load().localPreference, AdPrivacyPreference.unresolved);
    expect(restarted.load().localStorageStatus, LocalConsentStorageStatus.cleanupIncomplete);
    final retried = await restarted.clearLocalPreference();
    expect(retried.localStorageStatus, LocalConsentStorageStatus.ready);
    expect(restartedStore.disk.containsKey(_legacyChoice), isFalse);
    expect(restartedStore.disk.containsKey(_legacyTime), isFalse);
    expect(restarted.load().localPreference, AdPrivacyPreference.unresolved);
  });

  test('rapid save then reset serializes and latest subscriber state wins', () async {
    final gate = Completer<void>();
    final store = _FakeStore({})..firstWriteGate = gate;
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final container = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(consentProvider.notifier);
    final save = notifier.setLocalPreference(AdPrivacyPreference.allowAds);
    final reset = notifier.resetLocalPreference();
    expect(container.read(consentProvider).localStorageStatus,
        LocalConsentStorageStatus.saving);
    gate.complete();
    await save;
    await reset;
    expect(store.writes, ['allowAds', 'unresolved']);
    expect(container.read(consentProvider).localPreference,
        AdPrivacyPreference.unresolved);
    expect(container.read(consentProvider).localStorageStatus,
        LocalConsentStorageStatus.ready);
  });

  test('queued reset blocks prior allow before any I/O and survives rebuild', () async {
    final store = _FakeStore({
      _legacyChoice: 'allowAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    });
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final gate = Completer<void>();
    store.firstWriteGate = gate;
    final container = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(consentProvider.notifier);
    notifier.applyProviderResolution(_eligible);
    expect(container.read(consentProvider).canRequestAds, isTrue);
    final pending = notifier.resetLocalPreference();
    expect(store.writes, isEmpty);
    expect(repo.load().localStorageStatus, LocalConsentStorageStatus.saving);
    expect(container.read(consentProvider).canRequestAds, isFalse);
    container.invalidate(consentProvider);
    final rebuilt = container.read(consentProvider.notifier);
    rebuilt.applyProviderResolution(_eligible);
    expect(container.read(consentProvider).canRequestAds, isFalse);
    expect(container.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.saving);
    gate.complete();
    await pending;
    expect(container.read(consentProvider).localPreference, AdPrivacyPreference.unresolved);
    expect(container.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.ready);
    expect(container.read(consentProvider).canRequestAds, isFalse);
  });

  test('rejected reset remains blocked after dispose and recreation; retry settles', () async {
    final store = _FakeStore({
      _legacyChoice: 'allowAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    })..writeMode = _WriteMode.rejected;
    final first = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(SharedPreferencesConsentRepository.withStore(store)),
    ]);
    await first.read(consentProvider.notifier).resetLocalPreference();
    expect(first.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.rejected);
    first.dispose();
    final second = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(SharedPreferencesConsentRepository.withStore(store)),
    ]);
    addTearDown(second.dispose);
    final notifier = second.read(consentProvider.notifier);
    notifier.applyProviderResolution(_eligible);
    expect(second.read(consentProvider).canRequestAds, isFalse);
    expect(second.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.rejected);
    store.writeMode = _WriteMode.normal;
    await notifier.resetLocalPreference();
    expect(second.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.ready);
    expect(second.read(consentProvider).localPreference, AdPrivacyPreference.unresolved);
  });

  test('recovered error rebuild remains blocked until explicit valid new choice', () async {
    final store = _FakeStore({})..writeMode = _WriteMode.committedThenThrows;
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final container = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
    await container.read(consentProvider.notifier).setLocalPreference(AdPrivacyPreference.allowAds);
    container.invalidate(consentProvider);
    final rebuilt = container.read(consentProvider.notifier);
    rebuilt.applyProviderResolution(_eligible);
    expect(container.read(consentProvider).localStorageStatus,
        LocalConsentStorageStatus.recoveredAfterWriteError);
    expect(container.read(consentProvider).canRequestAds, isFalse);
    store.writeMode = _WriteMode.normal;
    await rebuilt.setLocalPreference(AdPrivacyPreference.allowAds);
    expect(container.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.ready);
    expect(container.read(consentProvider).canRequestAds, isTrue);
    expect(container.read(consentProvider).provider, _eligible);
  });

  test('newer queued intent cannot be cleared by older settlement; recreated listener updates', () async {
    final store = _FakeStore({
      _legacyChoice: 'allowAds', _legacyTime: '2026-12-01T10:00:00.000Z',
    });
    final firstGate = Completer<void>();
    final secondGate = Completer<void>();
    store.firstWriteGate = firstGate;
    final repo = SharedPreferencesConsentRepository.withStore(store);
    final first = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(repo),
    ]);
    final a = first.read(consentProvider.notifier).setLocalPreference(AdPrivacyPreference.allowAds);
    await Future<void>.delayed(Duration.zero);
    store.firstWriteGate = secondGate;
    final b = repo.clearLocalPreference();
    first.dispose();
    final second = ProviderContainer(overrides: [
      consentRepositoryProvider.overrideWithValue(SharedPreferencesConsentRepository.withStore(store)),
    ]);
    addTearDown(second.dispose);
    second.read(consentProvider.notifier).applyProviderResolution(_eligible);
    firstGate.complete();
    await a;
    expect(second.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.saving);
    expect(second.read(consentProvider).canRequestAds, isFalse);
    secondGate.complete();
    await b;
    expect(second.read(consentProvider).localPreference, AdPrivacyPreference.unresolved);
    expect(second.read(consentProvider).localStorageStatus, LocalConsentStorageStatus.ready);
  });

  test('timestamp parser rejects offset, missing Z, and normalized impossible dates', () {
    for (final date in [
      '2026-12-01T10:00:00.000+01:00',
      '2026-12-01T10:00:00.000',
      '2026-02-31T10:00:00.000Z',
    ]) {
      final legacy = SharedPreferencesConsentRepository.withStore(_FakeStore({
        _legacyChoice: 'allowAds', _legacyTime: date,
      })).load();
      final canonical = SharedPreferencesConsentRepository.withStore(_FakeStore({
        _record: jsonEncode({'version': 2, 'preference': 'allowAds', 'updatedAt': date}),
      })).load();
      expect(legacy.localStorageStatus, LocalConsentStorageStatus.unreadable);
      expect(canonical.localStorageStatus, LocalConsentStorageStatus.unreadable);
      expect(legacy.withProvider(_eligible).canRequestAds, isFalse);
      expect(canonical.withProvider(_eligible).canRequestAds, isFalse);
    }
  });

  test('unconfirmed storage statuses remain fail closed even with resolved provider', () {
    const provider = ProviderConsentSnapshot(
      status: ConsentProviderStatus.eligible,
      source: ConsentProviderSource.providerVerified,
      resolvedAt: null,
    );
    for (final status in LocalConsentStorageStatus.values) {
      final state = ConsentState(
        localPreference: AdPrivacyPreference.allowAds, localUpdatedAt: null,
        provider: provider, localStorageStatus: status,
      );
      expect(state.canRequestAds, status == LocalConsentStorageStatus.ready);
    }
  });
}

const _eligible = ProviderConsentSnapshot(
  status: ConsentProviderStatus.eligible,
  source: ConsentProviderSource.providerVerified,
  resolvedAt: null,
);

const _record = 'ad_privacy_record_v2';
const _legacyChoice = 'ad_privacy_preference_v1';
const _legacyTime = 'ad_privacy_preference_updated_at_v1';

enum _WriteMode { normal, rejected, committedThenThrows, committedThenFalse }

class _FakeStore implements ConsentPreferenceStore {
  _FakeStore(Map<String, Object> initial)
      : disk = Map.of(initial), cache = Map.of(initial);
  final Map<String, Object> disk;
  Map<String, Object> cache;
  _WriteMode writeMode = _WriteMode.normal;
  bool reloadFails = false;
  String? rejectRemoval;
  Completer<void>? firstWriteGate;
  final List<String> writes = [];

  @override Object get identity => this;
  @override bool containsKey(String key) => cache.containsKey(key);
  @override Object? get(String key) => cache[key];

  @override Future<bool> setString(String key, String value) async {
    cache[key] = value;
    if (key == _record) {
      final payload = jsonDecode(value) as Map<String, dynamic>;
      writes.add(payload['preference'] as String);
    }
    final gate = firstWriteGate;
    firstWriteGate = null;
    if (gate != null) await gate.future;
    if (writeMode == _WriteMode.rejected) return false;
    disk[key] = value;
    if (writeMode == _WriteMode.committedThenThrows) {
      throw StateError('committed then threw');
    }
    return writeMode != _WriteMode.committedThenFalse;
  }
  @override Future<bool> remove(String key) async {
    cache.remove(key);
    if (rejectRemoval == key) return false;
    disk.remove(key);
    return true;
  }
  @override Future<void> reload() async {
    if (reloadFails) throw StateError('reload unavailable');
    cache = Map.of(disk);
  }
}

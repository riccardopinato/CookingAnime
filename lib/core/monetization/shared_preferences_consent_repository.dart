import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'consent.dart';
import 'consent_repository.dart';

abstract interface class ConsentPreferenceStore {
  Object get identity;
  bool containsKey(String key);
  Object? get(String key);
  Future<bool> setString(String key, String value);
  Future<bool> remove(String key);
  Future<void> reload();
}

class _SharedPreferencesStore implements ConsentPreferenceStore {
  _SharedPreferencesStore(this._prefs);
  final SharedPreferences _prefs;
  @override Object get identity => _prefs;
  @override bool containsKey(String key) => _prefs.containsKey(key);
  @override Object? get(String key) => _prefs.get(key);
  @override Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);
  @override Future<bool> remove(String key) => _prefs.remove(key);
  @override Future<void> reload() => _prefs.reload();
}

class _ConsentStoreBarrier extends ChangeNotifier {
  int latestIntent = 0;
  ConsentState? snapshot;

  void publish(ConsentState next) {
    snapshot = next.localStorageStatus == LocalConsentStorageStatus.ready
        ? null
        : next;
    notifyListeners();
  }
}

class SharedPreferencesConsentRepository implements ConsentRepository {
  SharedPreferencesConsentRepository(SharedPreferences prefs)
      : _prefs = _SharedPreferencesStore(prefs);
  SharedPreferencesConsentRepository.withStore(this._prefs);

  static const _preferenceKey = 'ad_privacy_preference_v1';
  static const _updatedAtKey = 'ad_privacy_preference_updated_at_v1';
  static const _recordKey = 'ad_privacy_record_v2';

  final ConsentPreferenceStore _prefs;
  // All repositories in this process share one serialization boundary.
  static Future<void> _tail = Future<void>.value();
  static final _barriers = Expando<_ConsentStoreBarrier>('consent-store-barrier');
  _ConsentStoreBarrier get _barrier =>
      _barriers[_prefs.identity] ??= _ConsentStoreBarrier();

  @override
  void addLocalChangeListener(void Function() listener) =>
      _barrier.addListener(listener);

  @override
  void removeLocalChangeListener(void Function() listener) =>
      _barrier.removeListener(listener);

  // Block the previous allow synchronously, including time spent waiting in
  // the queue. An old operation may never clear a newer intent's barrier.
  Future<ConsentState> _enqueue(Future<ConsentState> Function() action) {
    final barrier = _barrier;
    final previous = load();
    final intent = ++barrier.latestIntent;
    // Reserve queue order before notifying potentially reentrant listeners.
    final operation = _serialize(() async {
      ConsentState result;
      try {
        result = await action();
      } catch (_) {
        result = _invalid(LocalConsentStorageStatus.uncertain);
      }
      if (intent == barrier.latestIntent) barrier.publish(result);
      return result;
    });
    barrier.publish(previous.withStorageStatus(LocalConsentStorageStatus.saving));
    return operation;
  }

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  ConsentState _invalid(LocalConsentStorageStatus status) =>
      ConsentState.initial.withStorageStatus(status);

  ConsentState _local(AdPrivacyPreference preference, DateTime? timestamp) =>
      ConsentState(localPreference: preference, localUpdatedAt: timestamp,
        provider: ProviderConsentSnapshot.unresolved);

  AdPrivacyPreference? _parsePreference(Object? value) {
    for (final preference in AdPrivacyPreference.values) {
      if (preference.name == value) return preference;
    }
    return null;
  }

  @override
  ConsentState load() => _barrier.snapshot ?? _readStored();

  DateTime? _parseUtcTimestamp(Object? value) {
    if (value is! String) return null;
    final date = DateTime.tryParse(value);
    // Both historical and canonical writers emit exact UTC ISO strings.
    // Reject parser normalization of invalid dates, offsets and missing Z.
    return date != null && date.isUtc && date.toIso8601String() == value
        ? date
        : null;
  }

  ConsentState _readStored() {
    try {
      // A present canonical record is authoritative, even if unreadable.
      // Never resurrect an older allow/block from legacy keys.
      if (_prefs.containsKey(_recordKey)) {
        final raw = _prefs.get(_recordKey);
        if (raw is! String) return _invalid(LocalConsentStorageStatus.unreadable);
        final data = jsonDecode(raw);
        if (data is! Map<String, dynamic> || data.length != 3 ||
            data['version'] != 2 || !data.containsKey('preference') ||
            !data.containsKey('updatedAt')) {
          return _invalid(LocalConsentStorageStatus.unreadable);
        }
        final preference = _parsePreference(data['preference']);
        final date = data['updatedAt'];
        if (preference == null) return _invalid(LocalConsentStorageStatus.unreadable);
        if (preference == AdPrivacyPreference.unresolved) {
          if (date != null) return _invalid(LocalConsentStorageStatus.unreadable);
          final hasLegacy = _prefs.containsKey(_preferenceKey) ||
              _prefs.containsKey(_updatedAtKey);
          return _local(preference, null).withStorageStatus(hasLegacy
              ? LocalConsentStorageStatus.cleanupIncomplete
              : LocalConsentStorageStatus.ready);
        }
        final timestamp = _parseUtcTimestamp(date);
        if (timestamp == null) {
          return _invalid(LocalConsentStorageStatus.unreadable);
        }
        return _local(preference, timestamp);
      }

      // Read legacy without migrating, creating or deleting data merely on launch.
      if (!_prefs.containsKey(_preferenceKey)) {
        return _prefs.containsKey(_updatedAtKey)
            ? _invalid(LocalConsentStorageStatus.cleanupIncomplete)
            : ConsentState.initial;
      }
      final preference = _parsePreference(_prefs.get(_preferenceKey));
      if (preference == null || preference == AdPrivacyPreference.unresolved) {
        return _invalid(LocalConsentStorageStatus.unreadable);
      }
      final rawDate = _prefs.get(_updatedAtKey);
      final timestamp = _parseUtcTimestamp(rawDate);
      final local = _local(preference, timestamp);
      return timestamp == null
          ? local.withStorageStatus(LocalConsentStorageStatus.unreadable)
          : local;
    } catch (_) {
      return _invalid(LocalConsentStorageStatus.unreadable);
    }
  }

  String _record(AdPrivacyPreference preference, DateTime? timestamp) =>
      jsonEncode({'version': 2, 'preference': preference.name,
        'updatedAt': timestamp?.toUtc().toIso8601String()});

  Future<ConsentState> _writeAndObserve(String expected, ConsentState intended) async {
    bool acknowledged = false;
    try {
      acknowledged = await _prefs.setString(_recordKey, expected);
    } catch (_) {
      // The platform may have committed before throwing; inspect reloaded data.
    }
    try {
      await _prefs.reload();
      if (_prefs.get(_recordKey) == expected) {
        return intended.withStorageStatus(acknowledged
            ? LocalConsentStorageStatus.ready
            : LocalConsentStorageStatus.recoveredAfterWriteError);
      }
      final actual = _readStored();
      return actual.localStorageStatus == LocalConsentStorageStatus.unreadable
          ? actual
          : actual.withStorageStatus(LocalConsentStorageStatus.rejected);
    } catch (_) {
      // The SharedPreferences cache can reflect an uncommitted in-memory write.
      return _invalid(LocalConsentStorageStatus.uncertain);
    }
  }

  @override
  Future<ConsentState> saveLocalPreference(AdPrivacyPreference preference) {
    if (preference == AdPrivacyPreference.unresolved) return clearLocalPreference();
    return _enqueue(() async {
      final timestamp = DateTime.now().toUtc();
      return _writeAndObserve(_record(preference, timestamp), _local(preference, timestamp));
    });
  }

  @override
  Future<ConsentState> clearLocalPreference() => _enqueue(() async {
    // First establish the canonical unset marker. Legacy cleanup must never
    // be allowed to make a previously stored choice authoritative again.
    final expected = _record(AdPrivacyPreference.unresolved, null);
    final reset = await _writeAndObserve(expected, ConsentState.initial);
    if (reset.localStorageStatus != LocalConsentStorageStatus.ready &&
        reset.localStorageStatus != LocalConsentStorageStatus.recoveredAfterWriteError) {
      return reset;
    }
    bool preferenceRemoved = false;
    bool dateRemoved = false;
    try { preferenceRemoved = await _prefs.remove(_preferenceKey); } catch (_) {}
    try { dateRemoved = await _prefs.remove(_updatedAtKey); } catch (_) {}
    try {
      await _prefs.reload();
      if (_prefs.get(_recordKey) != expected) {
        return _invalid(LocalConsentStorageStatus.uncertain);
      }
      if (!preferenceRemoved || !dateRemoved ||
          _prefs.containsKey(_preferenceKey) || _prefs.containsKey(_updatedAtKey)) {
        return reset.withStorageStatus(LocalConsentStorageStatus.cleanupIncomplete);
      }
      return reset;
    } catch (_) {
      // The canonical reset was observed, but legacy cleanup is unconfirmed.
      return reset.withStorageStatus(LocalConsentStorageStatus.cleanupIncomplete);
    }
  });
}

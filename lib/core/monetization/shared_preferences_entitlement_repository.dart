import 'package:shared_preferences/shared_preferences.dart';

import 'entitlement.dart';
import 'entitlement_repository.dart';

class SharedPreferencesEntitlementRepository
    implements EntitlementRepository {
  SharedPreferencesEntitlementRepository(this._prefs);

  // A v1 sandbox restore could misclassify a pending payment as owned.
  // Leave its data untouched, but require a new verified sandbox restore.
  static const _lifetimeKey = 'qa_sandbox_lifetime_entitlement_v2';
  static const _verifiedAtKey = 'qa_sandbox_lifetime_verified_at_v2';

  final SharedPreferences _prefs;

  @override
  EntitlementSnapshot loadCached() {
    if (!(_prefs.getBool(_lifetimeKey) ?? false)) {
      return EntitlementSnapshot.free;
    }

    final verifiedAt = DateTime.tryParse(
      _prefs.getString(_verifiedAtKey) ?? '',
    );
    if (verifiedAt == null) return EntitlementSnapshot.free;
    return EntitlementSnapshot(
      plan: AppPlan.lifetime,
      source: EntitlementSource.offlineCache,
      verifiedAt: verifiedAt,
    );
  }

  @override
  Future<void> cacheLifetime(EntitlementSnapshot snapshot) async {
    if (snapshot.plan != AppPlan.lifetime ||
        snapshot.source != EntitlementSource.qaOverride ||
        snapshot.verifiedAt == null) {
      throw ArgumentError('Only lifetime entitlement may be cached here.');
    }

    final timestampSaved = await _prefs.setString(
      _verifiedAtKey,
      snapshot.verifiedAt!.toUtc().toIso8601String(),
    );
    if (!timestampSaved || !await _prefs.setBool(_lifetimeKey, true)) {
      throw StateError('Sandbox entitlement persistence failed');
    }
  }

  @override
  Future<void> clearCached() async {
    await _prefs.remove(_lifetimeKey);
    await _prefs.remove(_verifiedAtKey);
  }
}

import 'dart:convert';

import '../../../../core/database/key_value_store.dart';
import '../../domain/entities/user_profile.dart';

/// Last known profile of the signed-in user, kept in the local database so the
/// app still opens when the network is down. One entry only: it holds the
/// profile of whoever is signed in on this phone.
class ProfileCache {
  ProfileCache(this._store);

  final KeyValueStore _store;

  static const key = 'auth.profile_cache.v1';

  Future<UserProfile?> read(String userId) async {
    final raw = await _store.read(key);
    if (raw == null) return null;
    try {
      final profile = UserProfile.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
      return profile.id == userId ? profile : null;
    } on Object {
      // Unreadable entry (for example written by another app version).
      await _store.delete(key);
      return null;
    }
  }

  Future<void> write(UserProfile profile) =>
      _store.write(key, jsonEncode(profile.toJson()));

  Future<void> clear() => _store.delete(key);
}

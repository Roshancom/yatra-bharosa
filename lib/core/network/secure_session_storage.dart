import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores the Supabase session (access + refresh token) in the Android
/// Keystore-backed secure storage instead of plain SharedPreferences, so the
/// refresh token is not readable from an unlocked backup or a rooted copy of
/// the app data.
///
/// If the stored value can no longer be decrypted (for example after a restore
/// from backup onto a new phone) it is discarded and the user signs in again,
/// rather than the app failing at startup.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({
    this._storage = const FlutterSecureStorage(),
    this.key = 'yatra_bharosa.supabase.session',
  });

  final FlutterSecureStorage _storage;
  final String key;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await accessToken()) != null;

  @override
  Future<String?> accessToken() async {
    try {
      return await _storage.read(key: key);
    } on PlatformException {
      await removePersistedSession();
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() async {
    try {
      await _storage.delete(key: key);
    } on PlatformException {
      // Nothing else to clean up; a corrupt entry is overwritten on next login.
    }
  }
}

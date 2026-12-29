import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_env.dart';
import '../error/app_failure.dart';
import 'secure_session_storage.dart';

/// Initialises the Supabase singleton if this build is configured for it.
///
/// Returns false (and leaves Supabase uninitialised) when no URL/key is set,
/// which is allowed in dev while every feature still runs on demo data.
/// The session is persisted in Keystore-backed secure storage
/// ([SecureSessionStorage]) and restored automatically on the next launch.
Future<bool> initializeSupabase(AppEnv env) async {
  if (!env.isSupabaseConfigured) return false;
  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      // Email and phone flows use one-time codes typed into the app, so the
      // app never needs to act on a link opened from outside.
      detectSessionInUri: false,
    ),
    // Debug logs can include request details; keep them out of release builds.
    debug: kDebugMode && !env.isProduction,
  );
  return true;
}

/// The Supabase client. Data-layer code depends on this provider, never on
/// `Supabase.instance` directly, so tests can override it.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  final env = ref.watch(appEnvProvider);
  if (!env.isSupabaseConfigured) {
    throw const ConfigurationFailure(
      'Supabase is not configured: set SUPABASE_URL and '
      'SUPABASE_PUBLISHABLE_KEY in env/<flavour>.json',
    );
  }
  return Supabase.instance.client;
});

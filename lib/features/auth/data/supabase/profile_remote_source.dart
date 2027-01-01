import 'package:supabase_flutter/supabase_flutter.dart';

/// Raw access to `public.profiles`. Kept separate from the repository so the
/// caching and mapping logic can be tested without a network.
abstract interface class ProfileRemoteSource {
  Future<Map<String, Object?>?> fetch(String userId);

  Future<Map<String, Object?>> insert(Map<String, Object?> row);

  /// Returns null when no row matched (not visible to this user under RLS).
  Future<Map<String, Object?>?> update(
    String userId,
    Map<String, Object?> changes,
  );
}

class SupabaseProfileRemoteSource implements ProfileRemoteSource {
  SupabaseProfileRemoteSource(this._client);

  final SupabaseClient _client;

  // Every column of the user's own row, so the app also works with a server
  // that does not have the newest ones yet.
  @override
  Future<Map<String, Object?>?> fetch(String userId) =>
      _client.from('profiles').select().eq('id', userId).maybeSingle();

  @override
  Future<Map<String, Object?>> insert(Map<String, Object?> row) =>
      _client.from('profiles').insert(row).select().single();

  @override
  Future<Map<String, Object?>?> update(
    String userId,
    Map<String, Object?> changes,
  ) => _client
      .from('profiles')
      .update(changes)
      .eq('id', userId)
      .select()
      .maybeSingle();
}

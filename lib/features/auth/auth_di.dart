import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_env.dart';
import '../../core/database/database_providers.dart';
import '../../core/network/supabase_providers.dart';
import 'data/local/profile_cache.dart';
import 'data/profile_repository_impl.dart';
import 'data/supabase/profile_remote_source.dart';
import 'data/supabase/supabase_auth_repository.dart';
import 'data/unavailable_auth_repository.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/profile_repository.dart';

/// Supabase Auth when the build is configured, otherwise a repository that
/// refuses every request (there is no demo sign-in).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final env = ref.watch(appEnvProvider);
  if (!env.isSupabaseConfigured) return const UnavailableAuthRepository();
  return SupabaseAuthRepository(ref.watch(supabaseClientProvider).auth);
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return DefaultProfileRepository(
    remote: SupabaseProfileRemoteSource(ref.watch(supabaseClientProvider)),
    cache: ProfileCache(ref.watch(keyValueStoreProvider)),
  );
});

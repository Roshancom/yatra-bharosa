import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_providers.dart';
import '../../core/network/supabase_providers.dart';
import '../auth/presentation/controllers/session_controller.dart';
import '../trips/data/local/drift_recorded_trip_repository.dart';
import '../trips/domain/repositories/trip_share_store.dart';
import 'data/supabase/supabase_family_repository.dart';
import 'data/supabase/supabase_shared_trip_repository.dart';
import 'data/supabase/supabase_trip_sharing_remote.dart';
import 'domain/repositories/family_repository.dart';
import 'domain/repositories/shared_trip_repository.dart';
import 'domain/repositories/trip_sharing_remote.dart';
import 'domain/sharing/trip_share_sync.dart';

// Composition root for family links and trip sharing. There is no demo
// fallback: without a configured Supabase project these providers fail with a
// ConfigurationFailure, which the screens show as an error.

final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => SupabaseFamilyRepository(ref.watch(supabaseClientProvider)),
);

final tripSharingRemoteProvider = Provider<TripSharingRemote>(
  (ref) => SupabaseTripSharingRemote(ref.watch(supabaseClientProvider)),
);

final sharedTripRepositoryProvider = Provider<SharedTripRepository>(
  (ref) => SupabaseSharedTripRepository(ref.watch(supabaseClientProvider)),
);

/// Upload bookkeeping of the signed-in traveller's trips on this phone.
final tripShareStoreProvider = Provider<TripShareStore>(
  (ref) => DriftRecordedTripRepository.forOwner(
    ref.watch(appDatabaseProvider),
    ownerId: ref.watch(authUserProvider.select((user) => user?.id)),
  ),
);

final tripShareSyncProvider = Provider<TripShareSync>((ref) {
  final sync = TripShareSync(
    store: ref.watch(tripShareStoreProvider),
    remote: ref.watch(tripSharingRemoteProvider),
  );
  ref.onDispose(sync.dispose);
  return sync;
});

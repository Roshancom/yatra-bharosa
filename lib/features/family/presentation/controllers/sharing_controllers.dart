import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/error/error_reporter.dart';
import '../../../auth/presentation/controllers/session_controller.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../domain/sharing/sync_scheduler.dart';
import '../../domain/sharing/sync_status.dart';
import '../../domain/sharing/trip_share_sync.dart';
import '../../family_di.dart';

/// Points of [tripId] recorded but not yet confirmed by the server.
final pendingUploadCountProvider = StreamProvider.autoDispose
    .family<int, String>(
      (ref, tripId) =>
          ref.watch(tripShareStoreProvider).watchPendingPointCount(tripId),
    );

/// User ids that can currently follow [tripId] (asked from the server).
final tripSharedWithProvider = FutureProvider.autoDispose
    .family<Set<String>, String>(
      (ref, tripId) => ref.watch(tripSharingRemoteProvider).sharedWith(tripId),
    );

/// Last sync result per trip id.
final shareSyncReportsProvider =
    StreamProvider.autoDispose<Map<String, ShareSyncReport>>((ref) async* {
      final sync = ref.watch(tripShareSyncProvider);
      yield sync.reports;
      yield* sync.reportChanges;
    });

/// The upload scheduler while a user is signed in on a build with Supabase
/// configured; null otherwise. Kept alive by the app widget.
///
/// Triggers: start-up (points left from before a restart), new points of
/// the current trip (debounced), the trip ending, app resume, a network
/// appearing (immediate, backoff reset), retries with backoff after
/// failures, and a slow safety poll.
///
/// Uploads run in the app's main isolate, which the foreground tracking
/// service keeps alive while a trip records. If Android still removes the app
/// process, points wait in SQLite and are sent when the app is opened again.
final syncSchedulerProvider = Provider<SyncScheduler?>((ref) {
  if (!ref.watch(appEnvProvider).isSupabaseConfigured) return null;
  if (ref.watch(authUserProvider.select((user) => user?.id)) == null) {
    return null;
  }

  final sync = ref.watch(tripShareSyncProvider);
  final scheduler = SyncScheduler(
    sync: sync.syncNow,
    connectivity: ref.watch(connectivityMonitorProvider),
  );

  // New points of the trip being recorded (written by the service isolate),
  // or the trip ending (the server must be told).
  ref.listen(currentTripProvider, (previous, next) {
    final before = previous?.value;
    final now = next.value;
    if ((now == null && before != null) ||
        (now != null &&
            (before?.pointCount != now.pointCount ||
                before?.shareState != now.shareState))) {
      scheduler.requestSync();
    }
  });

  final lifecycle = AppLifecycleListener(
    onResume: () => scheduler.requestSync(immediate: true),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    scheduler.dispose();
  });
  scheduler.start().catchError((Object error, StackTrace stack) {
    ref.read(errorReporterProvider).report(error, stack, context: 'sync start');
  });
  return scheduler;
});

/// Live state of the upload engine (idle / syncing / offline / retrying).
final syncStatusProvider = StreamProvider.autoDispose<SyncStatus>((ref) async* {
  final scheduler = ref.watch(syncSchedulerProvider);
  if (scheduler == null) return;
  yield scheduler.status;
  yield* scheduler.statuses;
});

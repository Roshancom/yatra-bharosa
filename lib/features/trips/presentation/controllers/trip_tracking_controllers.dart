import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_reporter.dart';
import '../../domain/entities/location_fix.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/track_point.dart';
import '../../domain/services/tracking_service.dart';
import '../../trips_di.dart';

/// The signed-in traveller's trip in progress (recording or paused), if any.
final currentTripProvider = StreamProvider<RecordedTrip?>(
  (ref) => ref.watch(recordedTripRepositoryProvider).watchCurrentTrip(),
);

/// Points of a trip, oldest first.
final tripPointsProvider = StreamProvider.autoDispose
    .family<List<TrackPoint>, String>(
      (ref, tripId) =>
          ref.watch(recordedTripRepositoryProvider).watchPoints(tripId),
    );

final tripByIdProvider = StreamProvider.autoDispose
    .family<RecordedTrip?, String>(
      (ref, tripId) =>
          ref.watch(recordedTripRepositoryProvider).watchTrip(tripId),
    );

/// Trip history, newest first.
final completedTripsProvider = StreamProvider.autoDispose<List<RecordedTrip>>(
  (ref) => ref.watch(recordedTripRepositoryProvider).watchCompletedTrips(),
);

/// Ticks every second while a screen shows a running duration. Overridden in
/// tests with a fixed time.
final clockTickProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now().toUtc();
  yield* Stream.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now().toUtc(),
  );
});

/// Whether location can be used now; null means yes.
class LocationAccessNotifier extends AsyncNotifier<LocationAccessProblem?> {
  @override
  Future<LocationAccessProblem?> build() =>
      ref.watch(locationServiceProvider).checkAccess();

  /// Shows the system permission prompt when Android still allows it.
  Future<LocationAccessProblem?> request() async {
    final problem = await ref.read(locationServiceProvider).requestAccess();
    if (ref.mounted) state = AsyncData(problem);
    return problem;
  }

  Future<void> openSettings(LocationAccessProblem problem) =>
      ref.read(locationServiceProvider).openSettingsFor(problem);

  /// Re-checks, for example after returning from the settings screen.
  void recheck() => ref.invalidateSelf();
}

final locationAccessProvider =
    AsyncNotifierProvider<LocationAccessNotifier, LocationAccessProblem?>(
      LocationAccessNotifier.new,
    );

/// One fresh GPS fix for "you are here" before a trip starts.
final currentFixProvider = FutureProvider.autoDispose<LocationFix>((ref) async {
  final problem = await ref.watch(locationAccessProvider.future);
  if (problem != null) throw LocationAccessFailure(problem);
  return ref.watch(locationServiceProvider).currentFix();
});

/// What the background tracker reports that is not stored in the database.
@immutable
class TrackerStatus {
  const TrackerStatus({this.locationOff = false});

  /// The phone's location setting was switched off during recording.
  final bool locationOff;
}

/// Listens to the tracking service while the app runs: refreshes trip
/// queries when it stores points, and tracks the location-off state.
class TrackerStatusNotifier extends Notifier<TrackerStatus> {
  @override
  TrackerStatus build() {
    final subscription = ref
        .watch(trackingServiceProvider)
        .signals
        .listen(_onSignal);
    ref.onDispose(subscription.cancel);
    return const TrackerStatus();
  }

  void _onSignal(TrackingSignal signal) {
    switch (signal) {
      case TrackingSignal.pointRecorded:
      case TrackingSignal.tripPaused:
        // Written by the service isolate: re-run this isolate's queries.
        ref.read(recordedTripRepositoryProvider).notifyExternalChange();
        if (state.locationOff && signal == TrackingSignal.pointRecorded) {
          state = const TrackerStatus();
        }
      case TrackingSignal.locationOff:
        state = const TrackerStatus(locationOff: true);
      case TrackingSignal.locationOn:
        state = const TrackerStatus();
    }
  }
}

final trackerStatusProvider =
    NotifierProvider<TrackerStatusNotifier, TrackerStatus>(
      TrackerStatusNotifier.new,
    );

/// Keeps the background tracker consistent with the stored trip: once when
/// the app starts and each time it returns to the foreground (see
/// `TripTrackingCoordinator.reconcile`). Kept alive by the app widget.
final trackingLifecycleProvider = Provider<void>((ref) {
  Future<void> reconcile() async {
    try {
      ref.read(recordedTripRepositoryProvider).notifyExternalChange();
      await ref.read(deviceTripCoordinatorProvider).reconcile();
    } catch (error, stack) {
      ref
          .read(errorReporterProvider)
          .report(error, stack, context: 'reconcile trip tracking');
    }
  }

  final listener = AppLifecycleListener(
    onResume: () {
      ref.invalidate(locationAccessProvider);
      unawaited(reconcile());
    },
  );
  ref.onDispose(listener.dispose);
  unawaited(reconcile());
});

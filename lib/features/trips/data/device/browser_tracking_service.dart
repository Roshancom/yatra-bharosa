import 'dart:async';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/location_fix.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/repositories/recorded_trip_repository.dart';
import '../../domain/services/location_service.dart';
import '../../domain/services/tracking_service.dart';
import '../../domain/tracking/trip_recorder.dart';

/// [TrackingServiceController] for the web build.
///
/// A browser has no Android foreground service, so the open page records the
/// trip itself, with the same [TripRecorder] rules. Recording stops when the
/// tab closes; the app continues in a new segment when it is opened again
/// (see `TripTrackingCoordinator.reconcile`).
class BrowserTrackingService implements TrackingServiceController {
  BrowserTrackingService({
    required this._repository,
    required this._location,
    required this._newId,
    required this._onError,
  });

  final RecordedTripRepository _repository;
  final LocationService _location;
  final String Function() _newId;
  final void Function(Object error, StackTrace stack) _onError;

  final _signals = StreamController<TrackingSignal>.broadcast();
  StreamSubscription<LocationFix>? _fixes;
  Future<void> _queue = Future.value();

  @override
  bool get recordsInBackground => false;

  @override
  Future<bool> isRunning() async => _fixes != null;

  @override
  Future<void> start(RecordedTrip trip) async {
    await stop();
    final recorder = TripRecorder(repository: _repository, newId: _newId);
    late final StreamSubscription<LocationFix> subscription;
    // Fixes are handled one at a time so points are stored in order; those
    // still waiting when this recording stops are dropped.
    void enqueue(Future<void> Function() task) {
      _queue = _queue
          .then((_) async {
            if (identical(_fixes, subscription)) await task();
          })
          .catchError(_onError);
    }

    subscription = _location.fixes().listen(
      (fix) => enqueue(() async {
        switch (await recorder.record(trip, fix)) {
          case PointStored():
            _signals.add(TrackingSignal.pointRecorded);
          case NotRecording():
            // Paused, ended, or continued by another tab.
            await _cancel();
          case FixRejected():
            break;
        }
      }),
      onError: (Object error, StackTrace stack) => enqueue(() async {
        if (error is LocationAccessFailure) {
          await _pauseForPermission(trip);
        } else {
          // No position right now; the browser keeps trying.
          _onError(error, stack);
        }
      }),
    );
    _fixes = subscription;
  }

  Future<void> _pauseForPermission(RecordedTrip trip) async {
    await _cancel();
    await _repository.pauseTrip(
      trip.id,
      reason: PauseReason.permissionRevoked,
      now: DateTime.now().toUtc(),
    );
    _signals.add(TrackingSignal.tripPaused);
  }

  Future<void> _cancel() async {
    final fixes = _fixes;
    _fixes = null;
    await fixes?.cancel();
  }

  @override
  Future<void> stop() async {
    await _cancel();
    await _queue;
  }

  Future<void> dispose() async {
    await _cancel();
    await _signals.close();
  }

  @override
  Stream<TrackingSignal> get signals => _signals.stream;

  /// Battery optimisation is an Android setting.
  @override
  Future<bool> canRunUnrestricted() async => true;

  @override
  Future<void> openBatterySettings() async {}
}

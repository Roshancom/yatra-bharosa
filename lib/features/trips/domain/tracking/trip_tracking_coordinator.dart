import '../../../../core/error/app_failure.dart';
import '../entities/planned_route.dart';
import '../entities/recorded_trip.dart';
import '../repositories/recorded_trip_repository.dart';
import '../services/location_service.dart';
import '../services/tracking_service.dart';

/// Start / pause / resume / end, keeping the stored trip and the background
/// tracker in step. The UI calls only this; it never talks to the tracker or
/// the database directly.
class TripTrackingCoordinator {
  TripTrackingCoordinator({
    required this._repository,
    required this._location,
    required this._tracker,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final RecordedTripRepository _repository;
  final LocationService _location;
  final TrackingServiceController _tracker;
  final DateTime Function() _clock;

  Future<void> _ensureLocation() async {
    final problem = await _guarded(_location.requestAccess);
    if (problem != null) throw LocationAccessFailure(problem);
  }

  /// Platform errors of the GPS or tracker become a [TrackingFailure] that
  /// keeps the original error for the log.
  static Future<T> _guarded<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppFailure {
      rethrow;
    } catch (error, stack) {
      Error.throwWithStackTrace(
        TrackingFailure('Recording failed: ${error.runtimeType}', error),
        stack,
      );
    }
  }

  /// Starts recording a new trip. Asks for location permission first.
  Future<RecordedTrip> start({
    required String originLabel,
    required String destinationLabel,
    PlannedRoute planned = const PlannedRoute(),
    Set<String> shareWith = const {},
  }) async {
    await _ensureLocation();
    final trip = await _repository.startTrip(
      originLabel: originLabel,
      destinationLabel: destinationLabel,
      now: _clock(),
      planned: planned,
      shareWith: shareWith,
    );
    try {
      await _guarded(() => _tracker.start(trip));
    } catch (_) {
      // Nothing was recorded; do not leave a trip that can never move.
      await _repository.discardTrip(trip.id);
      rethrow;
    }
    return trip;
  }

  Future<RecordedTrip> pause(String tripId) async {
    await _tracker.stop();
    return _repository.pauseTrip(
      tripId,
      reason: PauseReason.user,
      now: _clock(),
    );
  }

  Future<RecordedTrip> resume(String tripId) async {
    await _ensureLocation();
    final trip = await _repository.resumeTrip(tripId, now: _clock());
    try {
      await _guarded(() => _tracker.start(trip));
    } catch (_) {
      await _repository.pauseTrip(
        tripId,
        reason: PauseReason.user,
        now: _clock(),
      );
      rethrow;
    }
    return trip;
  }

  Future<RecordedTrip> end(String tripId) async {
    await _tracker.stop();
    return _repository.endTrip(tripId, now: _clock());
  }

  /// Brings the tracker in line with the stored trip. Called when the app
  /// starts and whenever it returns to the foreground.
  ///
  /// * A trip still marked "recording" without a running tracker was
  ///   interrupted (app killed, phone restarted, update installed). Recording
  ///   restarts in a new segment, or the trip is paused with the reason if
  ///   location can no longer be used (for example permission revoked).
  /// * A tracker running with no recording trip is stopped.
  Future<RecordedTrip?> reconcile() async {
    final trip = await _repository.currentTrip();
    final running = await _tracker.isRunning();
    if (trip == null || trip.phase != TripPhase.recording) {
      if (running) await _tracker.stop();
      return trip;
    }
    if (running) return trip;

    final problem = await _location.checkAccess();
    if (problem != null) {
      await _tracker.stop(); // clears the "resume after restart" flag
      return _repository.pauseTrip(
        trip.id,
        reason: problem == LocationAccessProblem.serviceDisabled
            ? PauseReason.locationOff
            : PauseReason.permissionRevoked,
        now: _clock(),
      );
    }
    final continued = await _repository.startNewSegment(trip.id);
    await _tracker.start(continued);
    return continued;
  }
}

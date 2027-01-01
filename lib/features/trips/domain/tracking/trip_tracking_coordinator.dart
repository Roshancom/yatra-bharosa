import 'dart:async';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../entities/planned_route.dart';
import '../entities/recorded_trip.dart';
import '../repositories/recorded_trip_repository.dart';
import '../services/location_service.dart';
import '../services/tracking_service.dart';
import 'trip_arrival.dart';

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

  /// Whether the traveller is at the destination of [trip] now, or null when
  /// GPS cannot tell (no recent, accurate position, or no destination on the
  /// map) and the traveller has to say.
  Future<bool?> hasArrived(RecordedTrip trip) async {
    final destination = trip.planned.destination;
    if (destination == null) return null;

    final last = await _repository.lastPoint(trip.id);
    final recorded =
        last != null &&
            TripArrival.isReliable(
              recordedAt: last.recordedAt,
              accuracyM: last.accuracyM,
              now: _clock(),
            )
        ? last
        : null;
    var position = recorded == null
        ? null
        : GeoPoint(recorded.latitude, recorded.longitude);
    // While moving, points arrive every few seconds. After a gap ask the GPS
    // again; the recorded point is still used if that fails.
    if (recorded == null ||
        _clock().difference(recorded.recordedAt) > _pointFreshness) {
      position = await _positionNow() ?? position;
    }
    return position == null ? null : TripArrival.isNear(position, destination);
  }

  static const _pointFreshness = Duration(seconds: 30);
  static const _arrivalFixTimeout = Duration(seconds: 10);

  Future<GeoPoint?> _positionNow() async {
    try {
      final fix = await _location.currentFix().timeout(_arrivalFixTimeout);
      final reliable = TripArrival.isReliable(
        recordedAt: fix.recordedAt,
        accuracyM: fix.accuracyM,
        now: _clock(),
      );
      return reliable ? GeoPoint(fix.latitude, fix.longitude) : null;
    } on AppFailure {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  Future<RecordedTrip> end(String tripId, {bool? arrived}) async {
    await _tracker.stop();
    return _repository.endTrip(tripId, now: _clock(), arrived: arrived);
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

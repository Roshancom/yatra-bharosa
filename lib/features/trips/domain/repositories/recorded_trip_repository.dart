import '../entities/planned_route.dart';
import '../entities/recorded_trip.dart';
import '../entities/track_point.dart';

/// Trips and their GPS points, stored on the phone (offline-first).
///
/// Written by two isolates (UI and tracking service); every state change is a
/// single transaction. Failures are thrown as `AppFailure`s. Implementations
/// used by screens only expose the signed-in traveller's trips.
abstract interface class RecordedTripRepository {
  /// The trip being recorded or paused, if any. At most one exists.
  Future<RecordedTrip?> currentTrip();
  Stream<RecordedTrip?> watchCurrentTrip();

  Future<RecordedTrip?> trip(String id);
  Stream<RecordedTrip?> watchTrip(String id);

  /// Completed trips, newest first.
  Stream<List<RecordedTrip>> watchCompletedTrips();

  /// Points of [tripId] in recording order.
  Stream<List<TrackPoint>> watchPoints(String tripId);
  Future<TrackPoint?> lastPoint(String tripId);

  /// Creates a trip in the recording phase. Throws `ConflictFailure`
  /// (`YB_ACTIVE_TRIP_EXISTS`) if another trip is still active.
  Future<RecordedTrip> startTrip({
    required String originLabel,
    required String destinationLabel,
    required DateTime now,
    PlannedRoute planned = const PlannedRoute(),
    Set<String> shareWith = const {},
  });

  Future<RecordedTrip> pauseTrip(
    String id, {
    required PauseReason reason,
    required DateTime now,
  });

  /// Back to recording in a new segment (pause time is not counted).
  Future<RecordedTrip> resumeTrip(String id, {required DateTime now});

  /// Keeps recording but starts a new segment, after the tracker was
  /// interrupted (app killed, phone restarted) so no distance spans the gap.
  Future<RecordedTrip> startNewSegment(String id);

  /// [arrived] is whether the destination was reached; null when unknown.
  Future<RecordedTrip> endTrip(
    String id, {
    required DateTime now,
    bool? arrived,
  });

  /// Removes a trip that never recorded anything (failed start).
  Future<void> discardTrip(String id);

  /// Stores [point] and adds [distanceDeltaM] to the trip, atomically. Returns
  /// false (and stores nothing) unless the trip is recording in the point's
  /// segment, so late fixes after a pause or end are dropped.
  Future<bool> appendPoint(TrackPoint point, {required double distanceDeltaM});

  /// Re-runs watched queries after another isolate (the tracking service)
  /// wrote to the same database.
  void notifyExternalChange();
}

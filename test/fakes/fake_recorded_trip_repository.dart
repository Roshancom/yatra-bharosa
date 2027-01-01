import 'dart:async';

import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/planned_route.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';
import 'package:yatra_bharosa/features/trips/domain/repositories/recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/repositories/trip_share_store.dart';

/// In-memory [RecordedTripRepository] for widget tests (the Drift
/// implementation is covered by its own unit tests). Same rules: one active
/// trip, appendPoint only while recording the point's segment.
class FakeRecordedTripRepository
    implements RecordedTripRepository, TripShareStore {
  final _trips = <String, RecordedTrip>{};
  final _points = <TrackPoint>[];

  /// Upload status per point id: absent = pending, else 'synced'/'rejected'.
  final uploadStatus = <String, String>{};
  final _changes = StreamController<void>.broadcast();
  var _nextId = 0;

  List<RecordedTrip> get all => _trips.values.toList();

  void _changed() => _changes.add(null);

  Stream<T> _watch<T>(T Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<T>(
      onListen: () {
        controller.add(read());
        sub = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  RecordedTrip? _active() => _trips.values.where((t) => t.isActive).firstOrNull;

  /// Puts a trip directly into storage (e.g. one interrupted earlier).
  RecordedTrip seed(RecordedTrip trip) {
    _trips[trip.id] = trip;
    _changed();
    return trip;
  }

  @override
  Future<RecordedTrip?> currentTrip() async => _active();

  @override
  Stream<RecordedTrip?> watchCurrentTrip() => _watch(_active);

  @override
  Future<RecordedTrip?> trip(String id) async => _trips[id];

  @override
  Stream<RecordedTrip?> watchTrip(String id) => _watch(() => _trips[id]);

  @override
  Stream<List<RecordedTrip>> watchCompletedTrips() => _watch(
    () =>
        _trips.values.where((t) => !t.isActive).toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
  );

  @override
  Stream<List<TrackPoint>> watchPoints(String tripId) =>
      _watch(() => _points.where((p) => p.tripId == tripId).toList());

  @override
  Future<TrackPoint?> lastPoint(String tripId) async =>
      _points.where((p) => p.tripId == tripId).lastOrNull;

  @override
  Future<RecordedTrip> startTrip({
    required String originLabel,
    required String destinationLabel,
    required DateTime now,
    PlannedRoute planned = const PlannedRoute(),
    Set<String> shareWith = const {},
  }) async {
    if (_active() != null) {
      throw const ConflictFailure(
        ConflictFailure.activeTripExists,
        'Another trip is active',
      );
    }
    final trip = RecordedTrip(
      id: 'trip-${_nextId++}',
      originLabel: originLabel,
      destinationLabel: destinationLabel,
      phase: TripPhase.recording,
      startedAt: now,
      planned: planned,
      shareWith: shareWith,
    );
    return seed(trip);
  }

  RecordedTrip _require(String id) =>
      _trips[id] ?? (throw NotFoundFailure('Trip $id not found'));

  @override
  Future<RecordedTrip> pauseTrip(
    String id, {
    required PauseReason reason,
    required DateTime now,
  }) async {
    final t = _require(id);
    if (t.phase == TripPhase.paused) return t;
    if (t.phase != TripPhase.recording) {
      throw const ConflictFailure('YB_TRIP_STATE', 'not recording');
    }
    return seed(
      _copy(t, phase: TripPhase.paused, pausedAt: now, reason: reason),
    );
  }

  @override
  Future<RecordedTrip> resumeTrip(String id, {required DateTime now}) async {
    final t = _require(id);
    if (t.phase != TripPhase.paused) {
      throw const ConflictFailure('YB_TRIP_STATE', 'not paused');
    }
    return seed(
      _copy(
        t,
        phase: TripPhase.recording,
        segment: t.segment + 1,
        pausedTotal: t.pausedTotal + now.difference(t.pausedAt ?? now),
      ),
    );
  }

  @override
  Future<RecordedTrip> startNewSegment(String id) async {
    final t = _require(id);
    return seed(_copy(t, phase: t.phase, segment: t.segment + 1));
  }

  @override
  Future<RecordedTrip> endTrip(
    String id, {
    required DateTime now,
    bool? arrived,
  }) async {
    final t = _require(id);
    if (t.phase == TripPhase.completed) return t;
    final extra = t.phase == TripPhase.paused
        ? now.difference(t.pausedAt ?? now)
        : Duration.zero;
    return seed(
      _copy(
        t,
        phase: TripPhase.completed,
        endedAt: now,
        arrived: arrived,
        pausedTotal: t.pausedTotal + extra,
      ),
    );
  }

  @override
  Future<void> discardTrip(String id) async {
    _trips.remove(id);
    _points.removeWhere((p) => p.tripId == id);
    _changed();
  }

  @override
  Future<bool> appendPoint(
    TrackPoint point, {
    required double distanceDeltaM,
  }) async {
    final t = _trips[point.tripId];
    if (t == null ||
        t.phase != TripPhase.recording ||
        t.segment != point.segment) {
      return false;
    }
    _points.add(point);
    seed(
      RecordedTrip(
        id: t.id,
        originLabel: t.originLabel,
        destinationLabel: t.destinationLabel,
        phase: t.phase,
        startedAt: t.startedAt,
        pausedTotal: t.pausedTotal,
        segment: t.segment,
        distanceMeters: t.distanceMeters + distanceDeltaM,
        pointCount: t.pointCount + 1,
        lastPointAt: point.recordedAt,
        shareState: t.shareState,
        lastUploadedAt: t.lastUploadedAt,
        planned: t.planned,
        shareWith: t.shareWith,
      ),
    );
    return true;
  }

  int notifyCount = 0;

  @override
  void notifyExternalChange() {
    notifyCount++;
    _changed();
  }

  // --- TripShareStore ------------------------------------------------------

  @override
  Future<void> setShareState(
    String tripId,
    ShareState state, {
    Set<String>? shareWith,
  }) async {
    final t = _require(tripId);
    seed(_copy(t, phase: t.phase, shareState: state, shareWith: shareWith));
  }

  @override
  Future<List<RecordedTrip>> tripsWithShareWork() async => [
    for (final t in _trips.values)
      if (t.shareState == ShareState.active ||
          t.shareState == ShareState.stopPending ||
          t.shareState == ShareState.endPending)
        t,
  ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  List<TrackPoint> _pending(String tripId) => [
    for (final p in _points)
      if (p.tripId == tripId && !uploadStatus.containsKey(p.id)) p,
  ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

  @override
  Future<List<TrackPoint>> pendingPoints(
    String tripId, {
    int limit = 200,
  }) async => _pending(tripId).take(limit).toList();

  @override
  Stream<int> watchPendingPointCount(String tripId) =>
      _watch(() => _pending(tripId).length);

  @override
  Future<void> markPointsUploaded(
    String tripId,
    Iterable<String> ids,
    DateTime at, {
    Iterable<String> rejectedIds = const [],
  }) async {
    for (final id in ids) {
      uploadStatus[id] = 'synced';
    }
    for (final id in rejectedIds) {
      uploadStatus[id] = 'rejected';
    }
    final t = _require(tripId);
    seed(_copy(t, phase: t.phase, lastUploadedAt: at));
  }

  static RecordedTrip _copy(
    RecordedTrip t, {
    required TripPhase phase,
    int? segment,
    DateTime? pausedAt,
    PauseReason? reason,
    Duration? pausedTotal,
    DateTime? endedAt,
    ShareState? shareState,
    DateTime? lastUploadedAt,
    Set<String>? shareWith,
    bool? arrived,
  }) => RecordedTrip(
    id: t.id,
    originLabel: t.originLabel,
    destinationLabel: t.destinationLabel,
    phase: phase,
    startedAt: t.startedAt,
    endedAt: endedAt ?? t.endedAt,
    pausedAt: phase == TripPhase.paused ? pausedAt ?? t.pausedAt : null,
    pauseReason: phase == TripPhase.paused ? reason ?? t.pauseReason : null,
    pausedTotal: pausedTotal ?? t.pausedTotal,
    segment: segment ?? t.segment,
    distanceMeters: t.distanceMeters,
    pointCount: t.pointCount,
    lastPointAt: t.lastPointAt,
    shareState: shareState ?? t.shareState,
    lastUploadedAt: lastUploadedAt ?? t.lastUploadedAt,
    planned: t.planned,
    shareWith: shareWith ?? t.shareWith,
    arrived: arrived ?? t.arrived,
  );
}

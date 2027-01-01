import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/planned_route.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/track_point.dart';
import '../../domain/repositories/recorded_trip_repository.dart';
import '../../domain/repositories/trip_share_store.dart';

/// [RecordedTripRepository] on the on-device SQLite database.
///
/// The UI isolate and the tracking-service isolate each open their own
/// connection to the same file. To stay correct under that:
/// * every state change starts with a single conditional `UPDATE`, so the
///   transaction takes SQLite's write lock before it reads anything, and the
///   condition (phase, segment) is checked atomically with the write;
/// * the other isolate's changes reach this isolate's streams through
///   [notifyExternalChange].
///
/// Reads are scoped to one traveller ([DriftRecordedTripRepository.forOwner]):
/// several people can sign in on one phone and each sees only their own
/// trips. The tracking service and start-up reconciliation use
/// [DriftRecordedTripRepository.device], which sees the one trip the phone is
/// recording whoever started it.
class DriftRecordedTripRepository
    implements RecordedTripRepository, TripShareStore {
  /// Trips of [ownerId]; with no signed-in user ([ownerId] null) it sees
  /// nothing and cannot start trips.
  DriftRecordedTripRepository.forOwner(
    this._db, {
    required this._ownerId,
    String Function()? newId,
  }) : _deviceWide = false,
       _newId = newId ?? const Uuid().v7;

  /// All trips on the phone. Not for screens.
  DriftRecordedTripRepository.device(this._db, {String Function()? newId})
    : _ownerId = null,
      _deviceWide = true,
      _newId = newId ?? const Uuid().v7;

  final AppDatabase _db;
  final String Function() _newId;
  final String? _ownerId;
  final bool _deviceWide;

  /// Id generator for track points (UUID v7: unique and time-ordered).
  static String newPointId() => const Uuid().v7();

  static const _recording = 'recording';
  static const _paused = 'paused';
  static const _completed = 'completed';

  $LocalTripsTable get _trips => _db.localTrips;
  $LocalLocationPointsTable get _points => _db.localLocationPoints;

  /// Restricts a trips query to what this repository may see.
  Expression<bool> _visible($LocalTripsTable t) {
    if (_deviceWide) return const Constant(true);
    final owner = _ownerId;
    return owner == null ? const Constant(false) : t.ownerId.equals(owner);
  }

  SimpleSelectStatement<$LocalTripsTable, LocalTripRow> _activeQuery() =>
      _db.select(_trips)
        ..where((t) => _visible(t) & t.phase.isNotValue(_completed))
        ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)])
        ..limit(1);

  @override
  Future<RecordedTrip?> currentTrip() => ErrorMapper.guard(
    () async => _toTrip(await _activeQuery().getSingleOrNull()),
  );

  @override
  Stream<RecordedTrip?> watchCurrentTrip() =>
      _activeQuery().watchSingleOrNull().map(_toTrip);

  @override
  Future<RecordedTrip?> trip(String id) =>
      ErrorMapper.guard(() async => _toTrip(await _byId(id).getSingleOrNull()));

  @override
  Stream<RecordedTrip?> watchTrip(String id) =>
      _byId(id).watchSingleOrNull().map(_toTrip);

  @override
  Stream<List<RecordedTrip>> watchCompletedTrips() {
    final query = _db.select(_trips)
      ..where((t) => _visible(t) & t.phase.equals(_completed))
      ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)]);
    return query.watch().map((rows) => [for (final row in rows) _toTrip(row)!]);
  }

  @override
  Stream<List<TrackPoint>> watchPoints(String tripId) {
    final query = _db.select(_points)
      ..where((p) => p.tripId.equals(tripId) & _pointVisible(p))
      ..orderBy([
        (p) => OrderingTerm.asc(p.recordedAtMs),
        (p) => OrderingTerm.asc(p.segment),
      ]);
    return query.watch().map((rows) => [for (final row in rows) _toPoint(row)]);
  }

  @override
  Future<TrackPoint?> lastPoint(String tripId) => ErrorMapper.guard(() async {
    final query = _db.select(_points)
      ..where((p) => p.tripId.equals(tripId) & _pointVisible(p))
      ..orderBy([(p) => OrderingTerm.desc(p.recordedAtMs)])
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row == null ? null : _toPoint(row);
  });

  @override
  Future<RecordedTrip> startTrip({
    required String originLabel,
    required String destinationLabel,
    required DateTime now,
    PlannedRoute planned = const PlannedRoute(),
    Set<String> shareWith = const {},
  }) => ErrorMapper.guard(() async {
    final owner = _ownerId;
    if (owner == null) {
      throw const SessionExpiredFailure('Sign in to start a trip');
    }
    final origin = originLabel.trim();
    final destination = destinationLabel.trim();
    if (origin.isEmpty || destination.isEmpty) {
      throw const ValidationFailure(
        'YB_TRIP_LABELS',
        'Origin and destination are required',
      );
    }
    final id = _newId();
    await _db.transaction(() async {
      // INSERT ... SELECT ... WHERE NOT EXISTS: the check and the insert are
      // one statement, so two starts can never both succeed.
      final inserted = await _db.customUpdate(
        'INSERT INTO local_trips (id, owner_id, origin_label, '
        'destination_label, phase, started_at_ms, origin_lat, origin_lng, '
        'destination_lat, destination_lng, planned_distance_m, '
        'planned_duration_s, share_with) '
        'SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ? WHERE NOT EXISTS '
        "(SELECT 1 FROM local_trips WHERE phase != 'completed')",
        variables: [
          Variable.withString(id),
          Variable.withString(owner),
          Variable.withString(_clip(origin)),
          Variable.withString(_clip(destination)),
          Variable.withString(_recording),
          Variable.withInt(now.toUtc().millisecondsSinceEpoch),
          Variable<double>(planned.origin?.latitude),
          Variable<double>(planned.origin?.longitude),
          Variable<double>(planned.destination?.latitude),
          Variable<double>(planned.destination?.longitude),
          Variable<double>(planned.distanceMeters),
          Variable<int>(planned.duration?.inSeconds),
          Variable<String>(_encodeIds(shareWith)),
        ],
        updates: {_trips},
        updateKind: UpdateKind.insert,
      );
      if (inserted == 0) {
        throw const ConflictFailure(
          ConflictFailure.activeTripExists,
          'Another trip is still active',
        );
      }
    });
    return (await trip(id))!;
  });

  @override
  Future<RecordedTrip> pauseTrip(
    String id, {
    required PauseReason reason,
    required DateTime now,
  }) => _transition(
    id,
    sql:
        'UPDATE local_trips SET phase = ?, paused_at_ms = ?, pause_reason = ? '
        'WHERE id = ? AND phase = ?',
    variables: [
      Variable.withString(_paused),
      Variable.withInt(now.toUtc().millisecondsSinceEpoch),
      Variable.withString(reason.name),
      Variable.withString(id),
      Variable.withString(_recording),
    ],
    // Pausing a paused trip is a no-op (the tracker and the user can race).
    alreadyDone: (t) => t.phase == TripPhase.paused,
  );

  @override
  Future<RecordedTrip> resumeTrip(String id, {required DateTime now}) {
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    return _transition(
      id,
      sql:
          'UPDATE local_trips SET phase = ?, segment = segment + 1, '
          'paused_total_ms = paused_total_ms + '
          'MAX(0, ? - COALESCE(paused_at_ms, ?)), '
          'paused_at_ms = NULL, pause_reason = NULL '
          'WHERE id = ? AND phase = ?',
      variables: [
        Variable.withString(_recording),
        Variable.withInt(nowMs),
        Variable.withInt(nowMs),
        Variable.withString(id),
        Variable.withString(_paused),
      ],
      alreadyDone: (_) => false,
    );
  }

  @override
  Future<RecordedTrip> startNewSegment(String id) => _transition(
    id,
    sql:
        'UPDATE local_trips SET segment = segment + 1 '
        'WHERE id = ? AND phase = ?',
    variables: [Variable.withString(id), Variable.withString(_recording)],
    alreadyDone: (_) => false,
  );

  @override
  Future<RecordedTrip> endTrip(
    String id, {
    required DateTime now,
    bool? arrived,
  }) {
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    return _transition(
      id,
      sql:
          'UPDATE local_trips SET '
          'paused_total_ms = paused_total_ms + CASE WHEN phase = ? '
          'THEN MAX(0, ? - COALESCE(paused_at_ms, ?)) ELSE 0 END, '
          'phase = ?, ended_at_ms = ?, arrived = ?, '
          'paused_at_ms = NULL, pause_reason = NULL '
          'WHERE id = ? AND phase != ?',
      variables: [
        Variable.withString(_paused),
        Variable.withInt(nowMs),
        Variable.withInt(nowMs),
        Variable.withString(_completed),
        Variable.withInt(nowMs),
        Variable<bool>(arrived),
        Variable.withString(id),
        Variable.withString(_completed),
      ],
      alreadyDone: (t) => t.phase == TripPhase.completed,
    );
  }

  @override
  Future<void> discardTrip(String id) => ErrorMapper.guard(() async {
    // Points are removed by ON DELETE CASCADE.
    await (_db.delete(_trips)..where((t) => t.id.equals(id))).go();
  });

  @override
  Future<bool> appendPoint(
    TrackPoint point, {
    required double distanceDeltaM,
  }) => ErrorMapper.guard(() async {
    final atMs = point.recordedAt.toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      // Write first: only counts if the trip is recording this segment and
      // the point is newer than the last one (chronological order).
      final updated = await _db.customUpdate(
        'UPDATE local_trips SET distance_meters = distance_meters + ?, '
        'point_count = point_count + 1, last_point_at_ms = ? '
        'WHERE id = ? AND phase = ? AND segment = ? '
        'AND (last_point_at_ms IS NULL OR last_point_at_ms < ?)',
        variables: [
          Variable.withReal(distanceDeltaM < 0 ? 0 : distanceDeltaM),
          Variable.withInt(atMs),
          Variable.withString(point.tripId),
          Variable.withString(_recording),
          Variable.withInt(point.segment),
          Variable.withInt(atMs),
        ],
        updates: {_trips},
        updateKind: UpdateKind.update,
      );
      if (updated == 0) return false;
      await _db
          .into(_points)
          .insert(
            LocalLocationPointsCompanion.insert(
              id: point.id,
              tripId: point.tripId,
              segment: point.segment,
              recordedAtMs: atMs,
              lat: point.latitude,
              lng: point.longitude,
              accuracyM: point.accuracyM,
              altitudeM: Value(point.altitudeM),
              speedMps: Value(point.speedMps),
              headingDeg: Value(point.headingDeg),
              isMock: Value(point.isMock),
            ),
          );
      return true;
    });
  });

  Future<RecordedTrip> _transition(
    String id, {
    required String sql,
    required List<Variable<Object>> variables,
    required bool Function(RecordedTrip current) alreadyDone,
  }) => ErrorMapper.guard(() async {
    final changed = await _db.transaction(
      () => _db.customUpdate(
        sql,
        variables: variables,
        updates: {_trips},
        updateKind: UpdateKind.update,
      ),
    );
    final current = await trip(id);
    if (current == null) throw NotFoundFailure('Trip $id not found');
    if (changed == 0 && !alreadyDone(current)) {
      throw ConflictFailure(
        'YB_TRIP_STATE',
        'Trip is ${current.phase.name}; transition not allowed',
      );
    }
    return current;
  });

  SimpleSelectStatement<$LocalTripsTable, LocalTripRow> _byId(String id) =>
      _db.select(_trips)..where((t) => t.id.equals(id) & _visible(t));

  Expression<bool> _pointVisible($LocalLocationPointsTable p) {
    if (_deviceWide) return const Constant(true);
    final owner = _ownerId;
    if (owner == null) return const Constant(false);
    return p.tripId.isInQuery(
      _db.selectOnly(_trips)
        ..addColumns([_trips.id])
        ..where(_trips.ownerId.equals(owner)),
    );
  }

  @override
  void notifyExternalChange() {
    _db.notifyUpdates({
      TableUpdate.onTable(_trips, kind: UpdateKind.update),
      TableUpdate.onTable(_points, kind: UpdateKind.insert),
    });
  }

  static String _clip(String label) =>
      label.length <= 120 ? label : label.substring(0, 120);

  static String? _encodeIds(Set<String> ids) =>
      ids.isEmpty ? null : jsonEncode(ids.toList());

  static Set<String> _decodeIds(String? json) =>
      json == null ? const {} : {...(jsonDecode(json) as List).cast<String>()};

  static GeoPoint? _geoPoint(double? lat, double? lng) =>
      lat == null || lng == null ? null : GeoPoint(lat, lng);

  static DateTime? _time(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  static RecordedTrip? _toTrip(LocalTripRow? row) {
    if (row == null) return null;
    return RecordedTrip(
      id: row.id,
      originLabel: row.originLabel,
      destinationLabel: row.destinationLabel,
      phase: TripPhase.values.byName(row.phase),
      startedAt: _time(row.startedAtMs)!,
      endedAt: _time(row.endedAtMs),
      pausedAt: _time(row.pausedAtMs),
      pauseReason: switch (row.pauseReason) {
        null => null,
        final name => PauseReason.values.asNameMap()[name] ?? PauseReason.user,
      },
      pausedTotal: Duration(milliseconds: row.pausedTotalMs),
      segment: row.segment,
      distanceMeters: row.distanceMeters,
      pointCount: row.pointCount,
      lastPointAt: _time(row.lastPointAtMs),
      shareState: _shareStates[row.shareState] ?? ShareState.none,
      lastUploadedAt: _time(row.lastUploadedAtMs),
      planned: PlannedRoute(
        origin: _geoPoint(row.originLat, row.originLng),
        destination: _geoPoint(row.destinationLat, row.destinationLng),
        distanceMeters: row.plannedDistanceM,
        duration: switch (row.plannedDurationS) {
          null => null,
          final seconds => Duration(seconds: seconds),
        },
      ),
      shareWith: _decodeIds(row.shareWith),
      arrived: row.arrived,
    );
  }

  static const _shareStateNames = {
    ShareState.none: 'none',
    ShareState.active: 'active',
    ShareState.stopPending: 'stop_pending',
    ShareState.endPending: 'end_pending',
    ShareState.stopped: 'stopped',
  };
  static final _shareStates = {
    for (final e in _shareStateNames.entries) e.value: e.key,
  };

  // --- TripShareStore -------------------------------------------------------

  @override
  Future<void> setShareState(
    String tripId,
    ShareState state, {
    Set<String>? shareWith,
  }) => ErrorMapper.guard(() async {
    await (_db.update(
      _trips,
    )..where((t) => t.id.equals(tripId) & _visible(t))).write(
      LocalTripsCompanion(
        shareState: Value(_shareStateNames[state]!),
        shareWith: shareWith == null
            ? const Value.absent()
            : Value(_encodeIds(shareWith)),
      ),
    );
  });

  @override
  Future<List<RecordedTrip>> tripsWithShareWork() =>
      ErrorMapper.guard(() async {
        final rows =
            await (_db.select(_trips)
                  ..where(
                    (t) =>
                        _visible(t) &
                        t.shareState.isIn([
                          'active',
                          'stop_pending',
                          'end_pending',
                        ]),
                  )
                  ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]))
                .get();
        return [for (final row in rows) _toTrip(row)!];
      });

  SimpleSelectStatement<$LocalLocationPointsTable, LocalLocationPointRow>
  _pendingQuery(String tripId) => _db.select(_points)
    ..where(
      (p) =>
          p.tripId.equals(tripId) &
          p.syncStatus.equals('pending') &
          _pointVisible(p),
    );

  @override
  Future<List<TrackPoint>> pendingPoints(String tripId, {int limit = 200}) =>
      ErrorMapper.guard(() async {
        final query = _pendingQuery(tripId)
          ..orderBy([(p) => OrderingTerm.asc(p.recordedAtMs)])
          ..limit(limit);
        return [for (final row in await query.get()) _toPoint(row)];
      });

  @override
  Stream<int> watchPendingPointCount(String tripId) {
    final count = _points.id.count();
    final query = _db.selectOnly(_points)
      ..addColumns([count])
      ..where(
        _points.tripId.equals(tripId) &
            _points.syncStatus.equals('pending') &
            _pointVisible(_points),
      );
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<void> markPointsUploaded(
    String tripId,
    Iterable<String> ids,
    DateTime at, {
    Iterable<String> rejectedIds = const [],
  }) => ErrorMapper.guard(() async {
    final list = ids.toList();
    final rejected = rejectedIds.toList();
    await _db.transaction(() async {
      if (rejected.isNotEmpty) {
        await (_db.update(
          _points,
        )..where((p) => p.tripId.equals(tripId) & p.id.isIn(rejected))).write(
          const LocalLocationPointsCompanion(syncStatus: Value('rejected')),
        );
      }
      if (list.isNotEmpty) {
        await (_db.update(
          _points,
        )..where((p) => p.tripId.equals(tripId) & p.id.isIn(list))).write(
          const LocalLocationPointsCompanion(syncStatus: Value('synced')),
        );
      }
      await (_db.update(
        _trips,
      )..where((t) => t.id.equals(tripId) & _visible(t))).write(
        LocalTripsCompanion(
          lastUploadedAtMs: Value(at.toUtc().millisecondsSinceEpoch),
        ),
      );
    });
  });

  static TrackPoint _toPoint(LocalLocationPointRow row) => TrackPoint(
    id: row.id,
    tripId: row.tripId,
    segment: row.segment,
    recordedAt: _time(row.recordedAtMs)!,
    latitude: row.lat,
    longitude: row.lng,
    accuracyM: row.accuracyM,
    altitudeM: row.altitudeM,
    speedMps: row.speedMps,
    headingDeg: row.headingDeg,
    isMock: row.isMock,
  );
}

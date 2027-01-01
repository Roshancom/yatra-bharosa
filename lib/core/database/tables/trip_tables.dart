import 'package:drift/drift.dart';

/// Trips recorded on this phone (DATABASE_DESIGN §7 `local_trips`).
///
/// All times are UTC epoch milliseconds. `sync_status` is written now and used
/// by the uploader in roadmap phase P7.
@DataClassName('LocalTripRow')
class LocalTrips extends Table {
  @override
  String get tableName => 'local_trips';

  /// Client-generated UUID v7 (sortable, creatable offline).
  TextColumn get id => text()();

  /// Supabase auth user id of the traveller. Several people may sign in on
  /// one phone; each only sees their own trips.
  TextColumn get ownerId => text()();
  TextColumn get originLabel => text().withLength(min: 1, max: 120)();
  TextColumn get destinationLabel => text().withLength(min: 1, max: 120)();

  /// `recording`, `paused` or `completed`.
  TextColumn get phase => text()();
  IntColumn get startedAtMs => integer()();
  IntColumn get endedAtMs => integer().nullable()();

  /// Set while paused; cleared on resume.
  IntColumn get pausedAtMs => integer().nullable()();
  TextColumn get pauseReason => text().nullable()();

  /// Total time spent paused before the current pause (ms).
  IntColumn get pausedTotalMs => integer().withDefault(const Constant(0))();

  /// Recording segment; a new one starts on every resume so that distance is
  /// never counted across a gap.
  IntColumn get segment => integer().withDefault(const Constant(0))();
  RealColumn get distanceMeters => real().withDefault(const Constant(0))();
  IntColumn get pointCount => integer().withDefault(const Constant(0))();
  IntColumn get lastPointAtMs => integer().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Family sharing of this trip (schema v3): `none`, `active`,
  /// `stop_pending` / `end_pending` (to be sent when online) or `stopped`.
  TextColumn get shareState => text().withDefault(const Constant('none'))();

  /// When points were last confirmed by the server (UTC epoch ms).
  IntColumn get lastUploadedAtMs => integer().nullable()();

  /// The plan made on Start travel (schema v4). Null when unknown, for
  /// example a trip started offline from place names only.
  RealColumn get originLat => real().nullable()();
  RealColumn get originLng => real().nullable()();
  RealColumn get destinationLat => real().nullable()();
  RealColumn get destinationLng => real().nullable()();
  RealColumn get plannedDistanceM => real().nullable()();
  IntColumn get plannedDurationS => integer().nullable()();

  /// User ids (JSON array) of the family members last chosen for this trip,
  /// kept so a failed share can be repeated. Access itself is decided only by
  /// the server.
  TextColumn get shareWith => text().nullable()();

  /// Whether the trip ended at its destination (schema v5). Null while active
  /// and for trips that ended before this was recorded.
  BoolColumn get arrived => boolean().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// GPS fixes accepted for a trip (DATABASE_DESIGN §7 `local_location_points`).
@DataClassName('LocalLocationPointRow')
class LocalLocationPoints extends Table {
  @override
  String get tableName => 'local_location_points';

  /// Client-generated UUID v7; the primary key makes re-inserts no-ops, which
  /// is what prevents duplicate uploads later.
  TextColumn get id => text()();
  TextColumn get tripId =>
      text().references(LocalTrips, #id, onDelete: KeyAction.cascade)();
  IntColumn get segment => integer()();

  /// Device time of the fix, UTC epoch ms.
  IntColumn get recordedAtMs => integer()();
  RealColumn get lat => real()();
  RealColumn get lng => real()();
  RealColumn get accuracyM => real()();
  RealColumn get altitudeM => real().nullable()();
  RealColumn get speedMps => real().nullable()();
  RealColumn get headingDeg => real().nullable()();
  BoolColumn get isMock => boolean().withDefault(const Constant(false))();

  /// Upload state: `pending`, `synced` (the server confirmed this id) or
  /// `rejected` (the server refused it as invalid; never re-sent).
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

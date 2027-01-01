import '../../../../core/domain/geo_point.dart';

enum SharedTripStatus {
  active,
  completed,

  /// Ended before reaching the destination.
  incomplete,
  cancelled,
}

/// A trip as a guardian sees it (from the server; read access enforced by
/// RLS: only guardians the traveller shared it with, until sharing is stopped
/// or the family link is removed).
class SharedTrip {
  const SharedTrip({
    required this.id,
    required this.travellerId,
    required this.originLabel,
    required this.destinationLabel,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.origin,
    this.destination,
    this.lastLat,
    this.lastLng,
    this.lastAccuracyM,
    this.lastSpeedMps,
    this.lastPointAt,
    this.lastSyncedAt,
    this.pointCount = 0,
  });

  final String id;
  final String travellerId;
  final String originLabel;
  final String destinationLabel;
  final SharedTripStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;

  /// Where the trip starts and goes, when chosen on the map.
  final GeoPoint? origin;
  final GeoPoint? destination;
  final double? lastLat;
  final double? lastLng;
  final double? lastAccuracyM;
  final double? lastSpeedMps;

  /// When the phone recorded the latest point.
  final DateTime? lastPointAt;

  /// When the server last received points from the phone.
  final DateTime? lastSyncedAt;
  final int pointCount;

  /// Only an active trip has a live location.
  bool get isActive => status == SharedTripStatus.active;

  bool get hasLocation => lastLat != null && lastLng != null;

  String get title => '$originLabel → $destinationLabel';

  factory SharedTrip.fromRow(Map<String, dynamic> row) => SharedTrip(
    id: row['id'] as String,
    travellerId: row['owner_id'] as String,
    originLabel: row['origin_label'] as String,
    destinationLabel: row['destination_label'] as String,
    status: switch (row['status']) {
      'active' => SharedTripStatus.active,
      'incomplete' => SharedTripStatus.incomplete,
      'cancelled' => SharedTripStatus.cancelled,
      _ => SharedTripStatus.completed,
    },
    startedAt: _time(row['started_at'])!,
    endedAt: _time(row['ended_at']),
    origin: _point(row['origin_lat'], row['origin_lng']),
    destination: _point(row['destination_lat'], row['destination_lng']),
    lastLat: _num(row['last_lat']),
    lastLng: _num(row['last_lng']),
    lastAccuracyM: _num(row['last_accuracy_m']),
    lastSpeedMps: _num(row['last_speed_mps']),
    lastPointAt: _time(row['last_point_at']),
    lastSyncedAt: _time(row['last_synced_at']),
    pointCount: (row['point_count'] as num?)?.toInt() ?? 0,
  );
}

/// A location point of a shared trip.
class SharedPoint {
  const SharedPoint({
    required this.id,
    required this.recordedAt,
    required this.lat,
    required this.lng,
    this.accuracyM,
    this.speedMps,
  });

  final String id;
  final DateTime recordedAt;
  final double lat;
  final double lng;
  final double? accuracyM;
  final double? speedMps;

  factory SharedPoint.fromRow(Map<String, dynamic> row) => SharedPoint(
    id: row['id'] as String,
    recordedAt: _time(row['recorded_at'])!,
    lat: _num(row['lat'])!,
    lng: _num(row['lng'])!,
    accuracyM: _num(row['accuracy_m']),
    speedMps: _num(row['speed_mps']),
  );
}

/// Why a guardian's access to a trip ended.
enum ShareEndReason {
  /// The traveller stopped sharing with this guardian.
  stopped,

  /// The trip ended (servers before migration 20261230000000 only).
  ended,

  /// The family link was removed (by either side).
  unlinked,
}

/// The guardian's own share of a trip: ended when [revokedAt] is set.
class TripShareGrant {
  const TripShareGrant({
    required this.tripId,
    required this.sharedAt,
    this.revokedAt,
    this.endReason,
  });

  final String tripId;
  final DateTime sharedAt;
  final DateTime? revokedAt;
  final ShareEndReason? endReason;

  bool get isActive => revokedAt == null;

  factory TripShareGrant.fromRow(Map<String, dynamic> row) => TripShareGrant(
    tripId: row['trip_id'] as String,
    sharedAt: _time(row['shared_at'])!,
    revokedAt: _time(row['revoked_at']),
    endReason: switch (row['revoke_reason']) {
      'ended' => ShareEndReason.ended,
      'unlinked' => ShareEndReason.unlinked,
      'stopped' => ShareEndReason.stopped,
      _ => null,
    },
  );
}

DateTime? _time(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toUtc();

GeoPoint? _point(Object? lat, Object? lng) =>
    lat is num && lng is num ? GeoPoint(lat.toDouble(), lng.toDouble()) : null;

double? _num(Object? value) => (value as num?)?.toDouble();

import '../../../../core/domain/geo_point.dart';

/// What the traveller planned before starting: where the trip begins and
/// ends on the map, and the road distance and time expected between them.
///
/// Every part is optional, because a trip can also be started offline from
/// place names only.
final class PlannedRoute {
  const PlannedRoute({
    this.origin,
    this.destination,
    this.distanceMeters,
    this.duration,
  });

  final GeoPoint? origin;
  final GeoPoint? destination;
  final double? distanceMeters;
  final Duration? duration;

  @override
  bool operator ==(Object other) =>
      other is PlannedRoute &&
      other.origin == origin &&
      other.destination == destination &&
      other.distanceMeters == distanceMeters &&
      other.duration == duration;

  @override
  int get hashCode =>
      Object.hash(origin, destination, distanceMeters, duration);
}

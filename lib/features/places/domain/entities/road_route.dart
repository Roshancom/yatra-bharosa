import '../../../../core/domain/geo_point.dart';

/// A driving route between two places.
final class RoadRoute {
  const RoadRoute({
    required this.points,
    required this.distanceMeters,
    required this.duration,
  });

  /// The road's shape, from start to destination.
  final List<GeoPoint> points;
  final double distanceMeters;

  /// Estimated driving time without traffic, stops or road closures.
  final Duration duration;
}

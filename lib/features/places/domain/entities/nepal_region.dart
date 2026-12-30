import '../../../../core/domain/geo_point.dart';

/// Rough extent of Nepal: limits place search and frames an empty map. It
/// describes the service area and is never used as anyone's position.
abstract final class NepalRegion {
  static const southWest = GeoPoint(26.3, 80.0);
  static const northEast = GeoPoint(30.5, 88.3);
  static const center = GeoPoint(28.4, 84.15);
}

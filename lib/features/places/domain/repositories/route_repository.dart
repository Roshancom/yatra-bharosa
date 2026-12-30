import '../../../../core/domain/geo_point.dart';
import '../entities/road_route.dart';

abstract interface class RouteRepository {
  /// The driving route, or null when no road connects the two points.
  Future<RoadRoute?> drivingRoute(GeoPoint from, GeoPoint to);
}

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/network/json_http_client.dart';
import '../../domain/entities/road_route.dart';
import '../../domain/repositories/route_repository.dart';

/// [RouteRepository] over OSRM's HTTP API (OpenStreetMap roads).
class OsrmRouteRepository implements RouteRepository {
  OsrmRouteRepository(this._http, {required String baseUrl})
    : _base = Uri.parse(baseUrl);

  /// OSRM moves each point to the nearest road, however far away. Beyond this
  /// the route would not really reach the chosen place.
  static const _maxSnapMeters = 10000;

  final JsonHttpClient _http;
  final Uri _base;

  @override
  Future<RoadRoute?> drivingRoute(
    GeoPoint from,
    GeoPoint to,
  ) => ErrorMapper.guard(() async {
    String pair(GeoPoint p) =>
        '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}';
    final json = await _http.get(
      _base.replace(
        path: '${_base.path}/route/v1/driving/${pair(from)};${pair(to)}',
        // An encoded polyline is several times smaller than GeoJSON.
        queryParameters: {'overview': 'full', 'geometries': 'polyline'},
      ),
      // "No route" is reported as HTTP 400 with a code in the body.
      accept: const {200, 400},
    );
    final code = json['code'];
    if (code == 'NoRoute' || code == 'NoSegment') return null;
    if (code != 'Ok') throw UnexpectedFailure('OSRM error $code');

    final waypoints = (json['waypoints'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    if (waypoints.any((w) => (w['distance'] as num) > _maxSnapMeters)) {
      return null;
    }
    final route =
        (json['routes'] as List<dynamic>).first as Map<String, dynamic>;
    return RoadRoute(
      points: decodePolyline(route['geometry'] as String),
      distanceMeters: (route['distance'] as num).toDouble(),
      duration: Duration(seconds: (route['duration'] as num).round()),
    );
  });

  /// Decodes Google's encoded polyline format (5 decimals).
  static List<GeoPoint> decodePolyline(String encoded) {
    final points = <GeoPoint>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    int nextDelta() {
      var result = 0;
      var factor = 1;
      int chunk;
      do {
        chunk = encoded.codeUnitAt(index++) - 63;
        // Arithmetic, not shifts, so it is also right in JavaScript.
        result += (chunk & 0x1f) * factor;
        factor *= 32;
      } while (chunk >= 0x20);
      return result.isOdd ? -((result + 1) ~/ 2) : result ~/ 2;
    }

    while (index < encoded.length) {
      lat += nextDelta();
      lng += nextDelta();
      points.add(GeoPoint(lat / 1e5, lng / 1e5));
    }
    return points;
  }
}

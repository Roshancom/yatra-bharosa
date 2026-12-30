import 'dart:async';

import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/places/domain/entities/place.dart';
import 'package:yatra_bharosa/features/places/domain/entities/road_route.dart';
import 'package:yatra_bharosa/features/places/domain/repositories/place_search_repository.dart';
import 'package:yatra_bharosa/features/places/domain/repositories/route_repository.dart';

/// Test places only; production code never hardcodes positions.
const testPlaces = [
  Place(
    name: 'Kathmandu',
    address: 'Bagmati Province, Nepal',
    point: GeoPoint(27.71, 85.32),
  ),
  Place(
    name: 'Pokhara',
    address: 'Kaski, Gandaki Province, Nepal',
    point: GeoPoint(28.21, 83.99),
  ),
  Place(
    name: 'Butwal',
    address: 'Rupandehi, Lumbini Province, Nepal',
    point: GeoPoint(27.7, 83.45),
  ),
];

class FakePlaceSearchRepository implements PlaceSearchRepository {
  AppFailure? failWith;
  final searches = <String>[];
  final lookups = <GeoPoint>[];

  /// Name given to any point; null means nothing is known there.
  String? reverseName = 'Prithvi Highway';

  @override
  Future<List<Place>> search(String query) async {
    searches.add(query);
    if (failWith != null) throw failWith!;
    return [
      for (final p in testPlaces)
        if (p.name.toLowerCase().contains(query.toLowerCase())) p,
    ];
  }

  @override
  Future<Place?> reverse(GeoPoint point) async {
    lookups.add(point);
    if (failWith != null) throw failWith!;
    final name = reverseName;
    return name == null
        ? null
        : Place(name: name, address: 'Dhading, Nepal', point: point);
  }
}

class FakeRouteRepository implements RouteRepository {
  AppFailure? failWith;
  bool noRoute = false;

  /// When set, routes wait for it (to see the loading state).
  Completer<void>? gate;
  final requests = <(GeoPoint, GeoPoint)>[];

  @override
  Future<RoadRoute?> drivingRoute(GeoPoint from, GeoPoint to) async {
    requests.add((from, to));
    await gate?.future;
    if (failWith != null) throw failWith!;
    if (noRoute) return null;
    return RoadRoute(
      points: [from, const GeoPoint(27.85, 84.55), to],
      distanceMeters: 199400,
      duration: const Duration(hours: 5, minutes: 5),
    );
  }
}

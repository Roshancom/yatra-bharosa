import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/network/json_http_client.dart';
import 'package:yatra_bharosa/features/places/data/remote/osrm_route_repository.dart';
import 'package:yatra_bharosa/features/places/data/remote/photon_place_search_repository.dart';
import 'package:yatra_bharosa/features/places/domain/entities/place.dart';
import 'package:yatra_bharosa/features/trips/domain/planning/same_place.dart';

void main() {
  late http.Request request;

  JsonHttpClient client(Object body, {int status = 200}) => JsonHttpClient(
    MockClient((r) async {
      request = r;
      return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
    }),
    userAgent: 'com.example.test',
  );

  Map<String, Object> feature(Map<String, Object> properties) => {
    'properties': properties,
    'geometry': {
      'type': 'Point',
      'coordinates': [83.99, 28.21],
    },
  };

  group('Photon', () {
    PhotonPlaceSearchRepository photon(Object body, {int status = 200}) =>
        PhotonPlaceSearchRepository(
          client(body, status: status),
          baseUrl: 'https://photon.example.com',
        );

    test('search returns named places in Nepal without duplicates', () async {
      final pokhara = feature({
        'name': 'पोखरा',
        'county': 'Kaski',
        'state': 'Gandaki Province',
        'country': 'Nepal',
      });
      final places = await photon({
        'features': [
          pokhara,
          pokhara,
          feature({'street': 'Lake Road', 'housenumber': '7', 'city': 'X'}),
          feature({'osm_key': 'place'}),
        ],
      }).search(' pokh ');

      expect(request.url.path, '/api/');
      expect(request.url.queryParameters['q'], 'pokh');
      expect(request.url.queryParameters['bbox'], '80.0,26.3,88.3,30.5');
      expect(request.headers['User-Agent'], 'com.example.test');
      expect(places, const [
        Place(
          name: 'पोखरा',
          address: 'Kaski, Gandaki Province, Nepal',
          point: GeoPoint(28.21, 83.99),
        ),
        Place(name: 'Lake Road 7', address: 'X', point: GeoPoint(28.21, 83.99)),
      ]);
    });

    test('reverse keeps the chosen point, not the nearest object', () async {
      const point = GeoPoint(28.2, 84);
      final place = await photon({
        'features': [
          feature({'name': 'Prithvi Highway', 'country': 'Nepal'}),
        ],
      }).reverse(point);
      expect(place?.name, 'Prithvi Highway');
      expect(place?.point, point);
      expect(await photon({'features': <Object>[]}).reverse(point), isNull);
    });

    test('a busy server is a network failure', () async {
      await expectLater(
        photon({'message': 'slow down'}, status: 429).search('pokhara'),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });

  group('OSRM', () {
    const from = GeoPoint(27.71, 85.32);
    const to = GeoPoint(28.21, 83.99);

    OsrmRouteRepository osrm(Object body, {int status = 200}) =>
        OsrmRouteRepository(
          client(body, status: status),
          baseUrl: 'https://osrm.example.com',
        );

    Map<String, Object> ok({double snap = 12}) => {
      'code': 'Ok',
      'routes': [
        {
          // Google's documented example polyline.
          'geometry': '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
          'distance': 199372.9,
          'duration': 10465.1,
        },
      ],
      'waypoints': [
        {'distance': snap},
        {'distance': 3},
      ],
    };

    test('reads the shape, distance and time', () async {
      final route = await osrm(ok()).drivingRoute(from, to);
      expect(
        request.url.path,
        '/route/v1/driving/85.320000,27.710000;83.990000,28.210000',
      );
      expect(route?.points, const [
        GeoPoint(38.5, -120.2),
        GeoPoint(40.7, -120.95),
        GeoPoint(43.252, -126.453),
      ]);
      expect(route?.distanceMeters, 199372.9);
      expect(route?.duration, const Duration(seconds: 10465));
    });

    test('no road, or a road far from the chosen place, is no route', () async {
      expect(
        await osrm({'code': 'NoRoute'}, status: 400).drivingRoute(from, to),
        isNull,
      );
      expect(await osrm(ok(snap: 25000)).drivingRoute(from, to), isNull);
    });

    test('other errors are failures, not "no route"', () async {
      await expectLater(
        osrm({'code': 'InvalidUrl'}, status: 400).drivingRoute(from, to),
        throwsA(isA<UnexpectedFailure>()),
      );
      await expectLater(
        osrm({'code': 'x'}, status: 503).drivingRoute(from, to),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });

  test('places are the same by distance, or by name without a position', () {
    const a = Place(name: 'Kalanki', point: GeoPoint(27.6933, 85.2817));
    const near = Place(name: 'Ring Road', point: GeoPoint(27.6934, 85.2818));
    const far = Place(name: 'Kalanki', point: GeoPoint(27.8, 85.2817));
    expect(isSamePlace(a, near), isTrue);
    expect(isSamePlace(a, far), isFalse);
    expect(isSamePlace(a, const Place(name: ' kalanki ')), isTrue);
    expect(isSamePlace(a, const Place(name: 'Pokhara')), isFalse);
  });
}

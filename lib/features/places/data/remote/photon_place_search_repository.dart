import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/network/json_http_client.dart';
import '../../domain/entities/nepal_region.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/place_search_repository.dart';

/// [PlaceSearchRepository] over Photon (OpenStreetMap data).
class PhotonPlaceSearchRepository implements PlaceSearchRepository {
  PhotonPlaceSearchRepository(this._http, {required String baseUrl})
    : _base = Uri.parse(baseUrl);

  static const _maxResults = 8;

  /// Trip labels are limited to 120 characters on the server.
  static const _maxNameLength = 120;

  final JsonHttpClient _http;
  final Uri _base;

  @override
  Future<List<Place>> search(String query) => ErrorMapper.guard(() async {
    const sw = NepalRegion.southWest;
    const ne = NepalRegion.northEast;
    final json = await _http.get(
      _base.replace(
        path: '${_base.path}/api/',
        queryParameters: {
          'q': query.trim(),
          'limit': '$_maxResults',
          'lang': 'en',
          'bbox':
              '${sw.longitude},${sw.latitude},${ne.longitude},${ne.latitude}',
        },
      ),
    );
    final seen = <(String, String)>{};
    return [
      for (final feature in _features(json))
        if (_toPlace(feature) case final place?
            // OSM often has several objects for one road or town.
            when seen.add((place.name, place.address)))
          place,
    ];
  });

  @override
  Future<Place?> reverse(GeoPoint point) => ErrorMapper.guard(() async {
    final json = await _http.get(
      _base.replace(
        path: '${_base.path}/reverse',
        queryParameters: {
          'lat': '${point.latitude}',
          'lon': '${point.longitude}',
          'lang': 'en',
          'limit': '1',
        },
      ),
    );
    final features = _features(json);
    return features.isEmpty ? null : _toPlace(features.first, at: point);
  });

  static List<Map<String, dynamic>> _features(Map<String, dynamic> json) =>
      (json['features'] as List<dynamic>).cast<Map<String, dynamic>>();

  /// Null when the feature has nothing to call it by.
  static Place? _toPlace(Map<String, dynamic> feature, {GeoPoint? at}) {
    final p = feature['properties'] as Map<String, dynamic>;
    String? text(String key) {
      final value = (p[key] as String?)?.trim() ?? '';
      return value.isEmpty ? null : value;
    }

    final street = [?text('street'), ?text('housenumber')].join(' ');
    final area = [
      if (street.isNotEmpty) street,
      ?(text('city') ?? text('district') ?? text('locality')),
      ?text('county'),
      ?text('state'),
      ?text('country'),
    ];
    final name = text('name') ?? area.firstOrNull;
    if (name == null) return null;
    final coordinates =
        (feature['geometry'] as Map<String, dynamic>)['coordinates']
            as List<dynamic>;
    return Place(
      name: name.length > _maxNameLength
          ? name.substring(0, _maxNameLength)
          : name,
      address: ({...area}..remove(name)).join(', '),
      point:
          at ??
          GeoPoint(
            (coordinates[1] as num).toDouble(),
            (coordinates[0] as num).toDouble(),
          ),
    );
  }
}

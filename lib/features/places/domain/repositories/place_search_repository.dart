import '../../../../core/domain/geo_point.dart';
import '../entities/place.dart';

/// Finds places by name and names points on the map.
abstract interface class PlaceSearchRepository {
  /// Places matching [query], best match first; empty when there are none.
  Future<List<Place>> search(String query);

  /// The place at [point] (keeping that exact point), or null when nothing
  /// is known nearby.
  Future<Place?> reverse(GeoPoint point);
}

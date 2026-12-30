import '../../../places/domain/entities/place.dart';
import '../tracking/geo_distance.dart';

/// Closer than this, start and destination are the same spot.
const _samePlaceMeters = 50;

/// Whether [a] and [b] are the same place: by distance when both positions
/// are known, otherwise by name.
bool isSamePlace(Place a, Place b) {
  final p = a.point;
  final q = b.point;
  if (p != null && q != null) {
    return distanceMeters(p.latitude, p.longitude, q.latitude, q.longitude) <=
        _samePlaceMeters;
  }
  return a.name.trim().toLowerCase() == b.name.trim().toLowerCase();
}

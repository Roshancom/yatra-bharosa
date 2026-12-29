import 'dart:math' as math;

/// Great-circle distance in metres between two WGS84 points (haversine).
///
/// Accurate to well under 0.5% for the short hops between GPS fixes, which is
/// far below GPS noise.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusM = 6371008.8; // IUGG mean radius
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusM * math.asin(math.min(1, math.sqrt(a)));
}

double _rad(double degrees) => degrees * math.pi / 180;

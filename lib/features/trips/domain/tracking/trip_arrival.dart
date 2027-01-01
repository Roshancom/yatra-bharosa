import '../../../../core/domain/geo_point.dart';
import 'geo_distance.dart';

/// Decides from GPS whether a trip reached its destination.
abstract final class TripArrival {
  /// Ending within this distance of the destination counts as arrived.
  static const radiusM = 2000.0;

  /// A position older than this does not say where the traveller is now.
  static const maxAge = Duration(minutes: 2);

  /// A position less accurate than this is not used.
  static const maxAccuracyM = 100.0;

  static bool isReliable({
    required DateTime recordedAt,
    required double accuracyM,
    required DateTime now,
  }) =>
      now.difference(recordedAt) <= maxAge &&
      accuracyM > 0 && // 0 means unknown
      accuracyM <= maxAccuracyM;

  static bool isNear(GeoPoint position, GeoPoint destination) =>
      distanceMeters(
        position.latitude,
        position.longitude,
        destination.latitude,
        destination.longitude,
      ) <=
      radiusM;
}

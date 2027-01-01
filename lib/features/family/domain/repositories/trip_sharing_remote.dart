import '../../../trips/domain/entities/recorded_trip.dart';
import '../../../trips/domain/entities/track_point.dart';

/// The traveller's side of sharing on the server. Every call is validated
/// there (owner, active family links); nothing here grants access by itself.
abstract interface class TripSharingRemote {
  /// Shares [trip] with exactly [guardianIds] (user ids of active family
  /// links). Creates the server trip on first use.
  Future<void> shareTrip(RecordedTrip trip, Set<String> guardianIds);

  /// User ids that currently have access to [tripId].
  Future<Set<String>> sharedWith(String tripId);

  Future<void> stopSharing(String tripId);

  /// [arrived] is false when the trip ended before its destination.
  Future<void> endTrip(
    String tripId,
    DateTime endedAt, {
    required bool arrived,
  });

  /// Uploads [points]; returns the ids the server has stored.
  Future<Set<String>> uploadPoints(String tripId, List<TrackPoint> points);
}

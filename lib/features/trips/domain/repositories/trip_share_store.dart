import '../entities/recorded_trip.dart';
import '../entities/track_point.dart';

/// Local bookkeeping for uploading shared trips: which trips have sharing
/// work, which points are not yet confirmed by the server.
///
/// Device-wide (not scoped to an account): used by the uploader only.
abstract interface class TripShareStore {
  /// Saves [state] and, when given, whom the trip is shared with.
  Future<void> setShareState(
    String tripId,
    ShareState state, {
    Set<String>? shareWith,
  });

  /// Trips whose sharing is not settled on the server (active, stop pending,
  /// end pending), oldest first.
  Future<List<RecordedTrip>> tripsWithShareWork();

  /// Points not yet confirmed by the server, oldest first.
  Future<List<TrackPoint>> pendingPoints(String tripId, {int limit = 200});

  Stream<int> watchPendingPointCount(String tripId);

  /// Marks exactly [ids] as uploaded and records [at] as the trip's last
  /// confirmed upload. [rejectedIds] were refused by the server as invalid
  /// and are not sent again.
  Future<void> markPointsUploaded(
    String tripId,
    Iterable<String> ids,
    DateTime at, {
    Iterable<String> rejectedIds = const [],
  });
}

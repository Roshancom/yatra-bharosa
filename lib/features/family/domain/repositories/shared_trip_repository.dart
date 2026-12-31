import '../entities/shared_trip.dart';

/// Live connection to the server for one watched trip.
enum LiveConnection {
  connecting,

  /// Subscribed: changes arrive as they happen.
  live,

  /// Lost; the app keeps retrying.
  offline,
}

/// Something that changed on a watched trip.
sealed class SharedTripEvent {
  const SharedTripEvent();
}

class TripChanged extends SharedTripEvent {
  const TripChanged(this.trip);
  final SharedTrip trip;
}

class PointAdded extends SharedTripEvent {
  const PointAdded(this.point);
  final SharedPoint point;
}

class ShareChanged extends SharedTripEvent {
  const ShareChanged(this.grant);
  final TripShareGrant grant;
}

class ConnectionChanged extends SharedTripEvent {
  const ConnectionChanged(this.connection);
  final LiveConnection connection;
}

/// Trips shared with the signed-in user (guardian side). Everything is read
/// under RLS: a revoked share simply stops being visible.
abstract interface class SharedTripRepository {
  /// Every trip shared with me, running or over. Throws when signed out: that
  /// must never look like "nothing is shared".
  Future<List<({TripShareGrant grant, SharedTrip trip})>> sharedWithMe();

  /// Emits whenever [sharedWithMe] may have changed: a trip was shared with me
  /// or taken away, one of [activeTripIds] changed, or the live connection
  /// (re)started and something may have been missed.
  Stream<void> watchSharedWithMe(Set<String> activeTripIds);

  /// The trip, or null when I may no longer see it.
  Future<SharedTrip?> fetchTrip(String tripId);

  /// My share of the trip (also when revoked), or null if there never was one.
  Future<TripShareGrant?> fetchGrant(String tripId);

  /// Points in recording order (at most [limit], the latest ones).
  Future<List<SharedPoint>> fetchPoints(String tripId, {int limit = 2000});

  /// Realtime changes of the trip, its points and my share of it.
  Stream<SharedTripEvent> watch(String tripId);
}

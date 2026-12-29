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
/// under RLS: a revoked share or an ended trip simply stops being visible.
abstract interface class SharedTripRepository {
  /// My active shares, with the trips still visible to me.
  Future<List<({TripShareGrant grant, SharedTrip trip})>> sharedWithMe();

  /// The trip, or null when I may no longer see it.
  Future<SharedTrip?> fetchTrip(String tripId);

  /// My share of the trip (also when revoked), or null if there never was one.
  Future<TripShareGrant?> fetchGrant(String tripId);

  /// Points in recording order (at most [limit], the latest ones).
  Future<List<SharedPoint>> fetchPoints(String tripId, {int limit = 2000});

  /// Realtime changes of the trip, its points and my share of it.
  Stream<SharedTripEvent> watch(String tripId);
}

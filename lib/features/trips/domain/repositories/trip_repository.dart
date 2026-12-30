import '../../../guardians/domain/entities/guardian.dart';
import '../entities/active_trip.dart';
import '../entities/route_checkpoint.dart';
import '../entities/trip_history_record.dart';

/// Builds and loads Yatri trips.
///
/// Prototype contract. Phase P5 replaces it with the offline-first async
/// `TripRepository` from API_DESIGN.md §10 (Drift + outbox + Supabase RPCs).
abstract interface class TripRepository {
  List<RouteCheckpoint> buildCheckpoints({
    required String origin,
    required String destination,
    required int totalDistanceKm,
    required int travelledKm,
  });

  ActiveTrip buildActiveTrip({
    required String origin,
    required String destination,
    required List<Guardian> guardians,
  });

  List<TripHistoryRecord> getYatriPastTrips();
}

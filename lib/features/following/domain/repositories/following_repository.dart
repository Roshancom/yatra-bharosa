import '../../../trips/domain/entities/trip_history_record.dart';
import '../entities/followed_yatri.dart';

/// Trips of Yatris who shared their journeys with the current user.
///
/// Prototype contract. Phase P8 replaces it with the Realtime-backed
/// `FollowRepository` from API_DESIGN.md §10.
abstract interface class FollowingRepository {
  List<FollowedYatri> getFollowedYatris();

  List<TripHistoryRecord> getAbhibhavakHistory();
}

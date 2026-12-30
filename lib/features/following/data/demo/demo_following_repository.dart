import '../../../trips/domain/entities/trip_enums.dart';
import '../../../trips/domain/entities/trip_history_record.dart';
import '../../../trips/domain/entities/trip_notification_event.dart';
import '../../../trips/domain/repositories/trip_repository.dart';
import '../../domain/entities/followed_yatri.dart';
import '../../domain/repositories/following_repository.dart';

/// DEMO ONLY: returns fixed sample data from the v1 prototype. Selected only
/// when `USE_DEMO_DATA=true` (see `core/config/app_env.dart`) and replaced by a
/// Supabase/Drift implementation in roadmap phase P8.
class DemoFollowingRepository implements FollowingRepository {
  DemoFollowingRepository(this._trips);

  final TripRepository _trips;

  @override
  List<FollowedYatri> getFollowedYatris() {
    final sitaCheckpoints = _trips.buildCheckpoints(
      origin: 'Kathmandu',
      destination: 'Pokhara',
      totalDistanceKm: 200,
      travelledKm: 88,
    );

    return [
      FollowedYatri(
        id: 'sita',
        name: 'Sita',
        phoneNumber: '+977 9841112233',
        status: TripStatus.live,
        origin: 'Kathmandu',
        destination: 'Pokhara',
        totalDistanceKm: 200,
        travelledKm: 88,
        speedKmh: 48,
        expectedArrival: '5:30 PM',
        lastUpdateText: 'Last update: just now · near Mugling',
        batteryPercent: 76,
        connectivity: ConnectivityChannel.online,
        checkpoints: sitaCheckpoints,
        trackingLink: 'https://yatrabharosa.app/track/YB-KAT-POK-101',
        events: const [
          TripNotificationEvent(
            id: 'sita-ev-2',
            type: TripEventType.checkpointCrossed,
            title: 'Checkpoint crossed',
            message: 'Sita crossed Thankot at 11:15 AM.',
            timestampLabel: '11:15 AM',
            channel: ConnectivityChannel.online,
          ),
          TripNotificationEvent(
            id: 'sita-ev-1',
            type: TripEventType.tripStarted,
            title: 'Trip started',
            message: 'Sita started a journey from Kathmandu to Pokhara.',
            timestampLabel: '10:30 AM',
            channel: ConnectivityChannel.online,
          ),
        ],
      ),
      const FollowedYatri(
        id: 'mohan',
        name: 'Mohan',
        phoneNumber: '+977 9841223344',
        status: TripStatus.scheduled,
        origin: 'Pokhara',
        destination: 'Butwal',
        scheduledLabel: 'Starts 6:00 AM',
      ),
      const FollowedYatri(
        id: 'kiran',
        name: 'Kiran',
        phoneNumber: '+977 9841334455',
        status: TripStatus.none,
      ),
    ];
  }

  @override
  List<TripHistoryRecord> getAbhibhavakHistory() {
    return const [
      TripHistoryRecord(
        id: 'ah-1',
        personName: 'Sita',
        route: 'Kathmandu to Chitwan',
        dateLabel: 'Nov 24 · Arrived 4:40 PM',
        distanceKm: 165,
      ),
      TripHistoryRecord(
        id: 'ah-2',
        personName: 'Mohan',
        route: 'Butwal to Kathmandu',
        dateLabel: 'Nov 18 · Arrived 6:15 PM',
        distanceKm: 255,
      ),
    ];
  }
}

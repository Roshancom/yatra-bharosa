import 'dart:math' as math;

import '../../../guardians/domain/entities/guardian.dart';
import '../../../places/domain/repositories/place_repository.dart';
import '../../domain/entities/active_trip.dart';
import '../../domain/entities/route_checkpoint.dart';
import '../../domain/entities/trip_enums.dart';
import '../../domain/entities/trip_history_record.dart';
import '../../domain/entities/trip_notification_event.dart';
import '../../domain/repositories/trip_repository.dart';

/// DEMO ONLY: returns fixed sample data from the v1 prototype. Selected only
/// when `USE_DEMO_DATA=true` (see `core/config/app_env.dart`) and replaced by a
/// Supabase/Drift implementation in roadmap phase P5.
///
/// Known prototype behaviour kept on purpose until P5 (PROJECT_AUDIT.md §5):
/// trips start part-way through the route and use synthetic times.
class DemoTripRepository implements TripRepository {
  DemoTripRepository(this._places);

  final PlaceRepository _places;

  int _estimateDistanceKm(String origin, String destination) {
    final places = _places.getDestinations();
    final orig = places.where(
      (d) => d.city.toLowerCase() == origin.trim().toLowerCase(),
    );
    final dest = places.where(
      (d) => d.city.toLowerCase() == destination.trim().toLowerCase(),
    );

    if (origin.trim().toLowerCase() == 'kathmandu' &&
        dest.isNotEmpty &&
        dest.first.distanceFromKathmanduKm > 0) {
      return dest.first.distanceFromKathmanduKm;
    }

    if (orig.isNotEmpty && dest.isNotEmpty) {
      if (orig.first.city == dest.first.city) return 15;
      const r = 6371.0;
      final dLat = (dest.first.latitude - orig.first.latitude) * math.pi / 180;
      final dLon =
          (dest.first.longitude - orig.first.longitude) * math.pi / 180;
      final lat1 = orig.first.latitude * math.pi / 180;
      final lat2 = dest.first.latitude * math.pi / 180;
      final a =
          math.sin(dLat / 2) * math.sin(dLat / 2) +
          math.cos(lat1) *
              math.cos(lat2) *
              math.sin(dLon / 2) *
              math.sin(dLon / 2);
      final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
      // Nepal highway curvature multiplier (~1.42x straight-line distance).
      return (r * c * 1.42).round().clamp(25, 950);
    }

    return dest.isNotEmpty && dest.first.distanceFromKathmanduKm > 0
        ? dest.first.distanceFromKathmanduKm
        : 200;
  }

  @override
  List<RouteCheckpoint> buildCheckpoints({
    required String origin,
    required String destination,
    required int totalDistanceKm,
    required int travelledKm,
  }) {
    final destMatch = _places.getDestinations().where(
      (d) => d.city.toLowerCase() == destination.trim().toLowerCase(),
    );
    final intermediateAndEnd = destMatch.isNotEmpty
        ? destMatch.first.checkpoints
        : ['Highway Gate', 'Midpoint Stop', destination.trim()];

    final names = [
      origin.trim().isEmpty ? 'Origin' : origin.trim(),
      ...intermediateAndEnd.where(
        (c) => c.toLowerCase() != origin.trim().toLowerCase(),
      ),
    ];

    final count = names.length;
    final List<RouteCheckpoint> checkpoints = [];
    bool assignedCurrent = false;

    for (var i = 0; i < count; i++) {
      final fraction = count <= 1 ? 1.0 : i / (count - 1);
      final km = (totalDistanceKm * fraction).round();
      final hour = 10 + (i * 2);
      final hour12 = hour > 12 ? hour - 12 : hour;
      final suffix = hour >= 12 ? 'PM' : 'AM';
      final expectedTime = '$hour12:30 $suffix';

      CheckpointStatus status;
      String? passedAt;
      if (travelledKm >= km) {
        status = CheckpointStatus.passed;
        passedAt = '$hour12:15 $suffix';
      } else if (!assignedCurrent) {
        assignedCurrent = true;
        status = CheckpointStatus.current;
      } else {
        status = CheckpointStatus.upcoming;
      }

      checkpoints.add(
        RouteCheckpoint(
          id: 'cp-$i-${names[i].toLowerCase().replaceAll(' ', '-')}',
          name: names[i],
          distanceFromOriginKm: km,
          expectedTimeLabel: expectedTime,
          progressPosition: fraction,
          status: status,
          passedAtLabel: passedAt,
        ),
      );
    }

    return checkpoints;
  }

  @override
  ActiveTrip buildActiveTrip({
    required String origin,
    required String destination,
    required List<Guardian> guardians,
  }) {
    final destMatch = _places.getDestinations().where(
      (d) => d.city.toLowerCase() == destination.trim().toLowerCase(),
    );
    final totalKm = _estimateDistanceKm(origin, destination);
    final arrival =
        destMatch.isNotEmpty && destMatch.first.estimatedArrival != 'Origin'
        ? destMatch.first.estimatedArrival
        : '5:30 PM';
    final travelled = totalKm == 200 ? 88 : (totalKm * 0.44).round();
    final cleanDest = destination.trim();
    final checkpoints = buildCheckpoints(
      origin: origin,
      destination: cleanDest,
      totalDistanceKm: totalKm,
      travelledKm: travelled,
    );

    final tripCode =
        'YB-${origin.substring(0, origin.length.clamp(0, 3)).toUpperCase()}-${cleanDest.substring(0, cleanDest.length.clamp(0, 3)).toUpperCase()}-101';

    final passedCps = checkpoints
        .where((c) => c.status == CheckpointStatus.passed)
        .toList();
    final latestPassed = passedCps.isNotEmpty ? passedCps.last.name : origin;

    return ActiveTrip(
      id: tripCode,
      origin: origin,
      destination: cleanDest,
      totalDistanceKm: totalKm,
      travelledKm: travelled,
      speedKmh: 48,
      expectedArrival: arrival,
      guardians: guardians,
      checkpoints: checkpoints,
      batteryPercent: 82,
      connectivity: ConnectivityChannel.online,
      lastSyncedLabel: 'Just now',
      events: [
        TripNotificationEvent(
          id: 'ev-start',
          type: TripEventType.tripStarted,
          title: 'Trip started',
          message:
              'Journey to $cleanDest shared with ${guardians.length} guardian(s).',
          timestampLabel: '10:30 AM',
          channel: ConnectivityChannel.online,
        ),
        if (passedCps.length > 1)
          TripNotificationEvent(
            id: 'ev-cp-init',
            type: TripEventType.checkpointCrossed,
            title: 'Checkpoint crossed',
            message: 'Passed $latestPassed ($travelled km covered).',
            timestampLabel: '12:15 PM',
            channel: ConnectivityChannel.online,
          ),
      ],
    );
  }

  @override
  List<TripHistoryRecord> getYatriPastTrips() {
    return const [
      TripHistoryRecord(
        id: 'yt-1',
        personName: 'Sita Sharma',
        route: 'Kathmandu to Chitwan',
        dateLabel: 'Nov 24 · Completed',
        distanceKm: 165,
      ),
      TripHistoryRecord(
        id: 'yt-2',
        personName: 'Sita Sharma',
        route: 'Pokhara to Kathmandu',
        dateLabel: 'Nov 10 · Completed',
        distanceKm: 200,
      ),
    ];
  }
}

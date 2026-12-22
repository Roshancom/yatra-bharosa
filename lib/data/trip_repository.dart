import 'dart:math' as math;

import '../core/theme/app_colors.dart';
import 'models.dart';

/// Backend abstraction so mock data can be swapped for Firebase + GPS later.
abstract interface class TripRepository {
  UserProfile getDefaultProfile();

  List<Guardian> getRelatives();

  List<NepalDestination> getDestinations();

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

  List<FollowedYatri> getFollowedYatris();

  List<TripHistoryRecord> getYatriPastTrips();

  List<TripHistoryRecord> getAbhibhavakHistory();
}

/// In-memory mock implementation matching the Yatra Bharosa sample data.
class MockTripRepository implements TripRepository {
  // TODO(firebase): Replace mock profile & auth state with Firebase Auth + Firestore.
  @override
  UserProfile getDefaultProfile() {
    return const UserProfile(
      fullName: 'Sita Sharma',
      phoneNumber: '+977 98XXXXXXXX',
      city: 'Kathmandu',
    );
  }

  // TODO(firebase): Load saved relatives from Firestore user contacts.
  @override
  List<Guardian> getRelatives() {
    return const [
      Guardian(
        id: 'sunita',
        name: 'Sunita',
        relation: 'Mother',
        phoneNumber: '+977 9841000001',
        avatarColor: AppColors.teal,
      ),
      Guardian(
        id: 'rajan',
        name: 'Rajan',
        relation: 'Brother',
        phoneNumber: '+977 9841000002',
        avatarColor: AppColors.navy,
      ),
      Guardian(
        id: 'anita',
        name: 'Anita',
        relation: 'Friend',
        phoneNumber: '+977 9841000003',
        avatarColor: AppColors.avatarMuted,
      ),
    ];
  }

  @override
  List<NepalDestination> getDestinations() {
    return const [
      NepalDestination(
        city: 'Kathmandu',
        distanceFromKathmanduKm: 0,
        estimatedArrival: 'Origin',
        latitude: 27.7172,
        longitude: 85.3240,
        checkpoints: ['Thankot', 'Nagdhunga'],
      ),
      NepalDestination(
        city: 'Pokhara',
        distanceFromKathmanduKm: 200,
        estimatedArrival: '5:30 PM',
        latitude: 28.2096,
        longitude: 83.9856,
        checkpoints: ['Thankot', 'Mugling', 'Dumre', 'Pokhara'],
      ),
      NepalDestination(
        city: 'Chitwan',
        distanceFromKathmanduKm: 165,
        estimatedArrival: '4:45 PM',
        latitude: 27.5291,
        longitude: 84.3542,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Chitwan'],
      ),
      NepalDestination(
        city: 'Butwal',
        distanceFromKathmanduKm: 255,
        estimatedArrival: '7:10 PM',
        latitude: 27.7006,
        longitude: 83.4484,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Butwal'],
      ),
      NepalDestination(
        city: 'Hetauda',
        distanceFromKathmanduKm: 130,
        estimatedArrival: '3:50 PM',
        latitude: 27.4287,
        longitude: 85.0322,
        checkpoints: ['Thankot', 'Naubise', 'Palung', 'Hetauda'],
      ),
      NepalDestination(
        city: 'Janakpur',
        distanceFromKathmanduKm: 225,
        estimatedArrival: '6:15 PM',
        latitude: 26.7271,
        longitude: 85.9407,
        checkpoints: ['Dhulikhel', 'Nepalthok', 'Bardibas', 'Janakpur'],
      ),
      NepalDestination(
        city: 'Biratnagar',
        distanceFromKathmanduKm: 395,
        estimatedArrival: '9:30 PM',
        latitude: 26.4525,
        longitude: 87.2718,
        checkpoints: ['Dhulikhel', 'Bardibas', 'Lahan', 'Itahari', 'Biratnagar'],
      ),
      NepalDestination(
        city: 'Dharan',
        distanceFromKathmanduKm: 380,
        estimatedArrival: '9:00 PM',
        latitude: 26.8065,
        longitude: 87.2846,
        checkpoints: ['Dhulikhel', 'Bardibas', 'Lahan', 'Dharan'],
      ),
      NepalDestination(
        city: 'Lumbini',
        distanceFromKathmanduKm: 280,
        estimatedArrival: '7:45 PM',
        latitude: 27.4698,
        longitude: 83.2757,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Butwal', 'Lumbini'],
      ),
      NepalDestination(
        city: 'Nepalgunj',
        distanceFromKathmanduKm: 515,
        estimatedArrival: '11:30 PM',
        latitude: 28.0500,
        longitude: 81.6167,
        checkpoints: ['Mugling', 'Butwal', 'Lamahi', 'Kohalpur', 'Nepalgunj'],
      ),
    ];
  }

  int _estimateDistanceKm(String origin, String destination) {
    final places = getDestinations();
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
      final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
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
    final destMatch = getDestinations().where(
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

  // TODO(geolocator): Compute live speed via Position.speed * 3.6 (m/s -> km/h)
  // and update travelled distance using Geolocator.distanceBetween.
  // TODO(firebase): Publish active trip updates to Firestore in real time.
  @override
  ActiveTrip buildActiveTrip({
    required String origin,
    required String destination,
    required List<Guardian> guardians,
  }) {
    final destMatch = getDestinations().where(
      (d) => d.city.toLowerCase() == destination.trim().toLowerCase(),
    );
    final totalKm = _estimateDistanceKm(origin, destination);
    final arrival = destMatch.isNotEmpty &&
            destMatch.first.estimatedArrival != 'Origin'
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

    final passedCps =
        checkpoints.where((c) => c.status == CheckpointStatus.passed).toList();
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
          message: 'Journey to $cleanDest shared with ${guardians.length} guardian(s).',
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

  // TODO(firebase): Stream live trips for Yatris who added this user as Abhibhavak.
  @override
  List<FollowedYatri> getFollowedYatris() {
    final sitaCheckpoints = buildCheckpoints(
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
        avatarColor: AppColors.teal,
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
        avatarColor: AppColors.navy,
        status: TripStatus.scheduled,
        origin: 'Pokhara',
        destination: 'Butwal',
        scheduledLabel: 'Starts 6:00 AM',
      ),
      const FollowedYatri(
        id: 'kiran',
        name: 'Kiran',
        phoneNumber: '+977 9841334455',
        avatarColor: AppColors.avatarMuted,
        status: TripStatus.none,
      ),
    ];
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

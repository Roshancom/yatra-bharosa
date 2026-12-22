import 'package:material_ui/material_ui.dart';

/// Active persona mode in Yatra Bharosa.
enum AppMode {
  yatri,
  abhibhavak,
}

/// Connectivity channel used for journey telemetry (Slide 6B).
enum ConnectivityChannel {
  online,
  smsFallback,
  offlineBuffered,
}

/// Status of a highway checkpoint along a route.
enum CheckpointStatus {
  passed,
  current,
  upcoming,
  delayed,
}

/// Automated event notifications sent to guardians.
enum TripEventType {
  tripStarted,
  checkpointCrossed,
  lowBattery,
  delayedCheckpoint,
  networkUnavailable,
  smsDispatched,
  sosTriggered,
  tripCompleted,
}

/// A predefined highway checkpoint along a Nepal intercity route.
class RouteCheckpoint {
  const RouteCheckpoint({
    required this.id,
    required this.name,
    required this.distanceFromOriginKm,
    required this.expectedTimeLabel,
    required this.progressPosition,
    this.status = CheckpointStatus.upcoming,
    this.passedAtLabel,
  });

  final String id;
  final String name;
  final int distanceFromOriginKm;
  final String expectedTimeLabel;
  final double progressPosition;
  final CheckpointStatus status;
  final String? passedAtLabel;

  RouteCheckpoint copyWith({
    CheckpointStatus? status,
    String? passedAtLabel,
  }) {
    return RouteCheckpoint(
      id: id,
      name: name,
      distanceFromOriginKm: distanceFromOriginKm,
      expectedTimeLabel: expectedTimeLabel,
      progressPosition: progressPosition,
      status: status ?? this.status,
      passedAtLabel: passedAtLabel ?? this.passedAtLabel,
    );
  }
}

/// Smart notification / incident event generated during a trip.
class TripNotificationEvent {
  const TripNotificationEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.timestampLabel,
    required this.channel,
    this.synced = true,
  });

  final String id;
  final TripEventType type;
  final String title;
  final String message;
  final String timestampLabel;
  final ConnectivityChannel channel;
  final bool synced;

  TripNotificationEvent copyWith({bool? synced}) {
    return TripNotificationEvent(
      id: id,
      type: type,
      title: title,
      message: message,
      timestampLabel: timestampLabel,
      channel: channel,
      synced: synced ?? this.synced,
    );
  }
}

/// Locally buffered telemetry packet waiting for internet reconnect.
class OfflineSyncPacket {
  const OfflineSyncPacket({
    required this.id,
    required this.tripId,
    required this.travelledKm,
    required this.speedKmh,
    required this.batteryPercent,
    required this.checkpointName,
    required this.recordedAtLabel,
    this.synced = false,
  });

  final String id;
  final String tripId;
  final int travelledKm;
  final int speedKmh;
  final int batteryPercent;
  final String checkpointName;
  final String recordedAtLabel;
  final bool synced;

  OfflineSyncPacket copyWith({bool? synced}) {
    return OfflineSyncPacket(
      id: id,
      tripId: tripId,
      travelledKm: travelledKm,
      speedKmh: speedKmh,
      batteryPercent: batteryPercent,
      checkpointName: checkpointName,
      recordedAtLabel: recordedAtLabel,
      synced: synced ?? this.synced,
    );
  }
}

/// User profile shared across both Yatri and Abhibhavak modes.
class UserProfile {
  const UserProfile({
    required this.fullName,
    required this.phoneNumber,
    required this.city,
    this.emergencyContact,
    this.hasPhoto = false,
  });

  final String fullName;
  final String phoneNumber;
  final String city;
  final String? emergencyContact;
  final bool hasPhoto;

  String get initial =>
      fullName.trim().isEmpty ? '?' : fullName.trim()[0].toUpperCase();

  UserProfile copyWith({
    String? fullName,
    String? phoneNumber,
    String? city,
    String? emergencyContact,
    bool? hasPhoto,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      city: city ?? this.city,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      hasPhoto: hasPhoto ?? this.hasPhoto,
    );
  }
}

/// A saved relative or guardian who can be chosen as an Abhibhavak.
class Guardian {
  const Guardian({
    required this.id,
    required this.name,
    required this.relation,
    required this.phoneNumber,
    required this.avatarColor,
  });

  final String id;
  final String name;
  final String relation;
  final String phoneNumber;
  final Color avatarColor;

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}

/// Status of a Yatri trip.
enum TripStatus {
  live,
  scheduled,
  none,
  completed,
}

/// An active trip started by the current user in Yatri mode.
class ActiveTrip {
  const ActiveTrip({
    required this.id,
    required this.origin,
    required this.destination,
    required this.totalDistanceKm,
    required this.travelledKm,
    required this.speedKmh,
    required this.expectedArrival,
    required this.guardians,
    this.checkpoints = const [],
    this.events = const [],
    this.pendingSyncQueue = const [],
    this.batteryPercent = 82,
    this.connectivity = ConnectivityChannel.online,
    this.isDelayed = false,
    this.isSosActive = false,
    this.lastSyncedLabel = 'Just now',
  });

  final String id;
  final String origin;
  final String destination;
  final int totalDistanceKm;
  final int travelledKm;
  final int speedKmh;
  final String expectedArrival;
  final List<Guardian> guardians;
  final List<RouteCheckpoint> checkpoints;
  final List<TripNotificationEvent> events;
  final List<OfflineSyncPacket> pendingSyncQueue;
  final int batteryPercent;
  final ConnectivityChannel connectivity;
  final bool isDelayed;
  final bool isSosActive;
  final String lastSyncedLabel;

  int get distanceLeftKm =>
      (totalDistanceKm - travelledKm).clamp(0, totalDistanceKm);

  double get progress =>
      totalDistanceKm == 0 ? 0 : (travelledKm / totalDistanceKm).clamp(0.0, 1.0);

  String get routeTitle => '$origin to $destination';

  String get trackingLink => 'https://yatrabharosa.app/track/$id';

  int get unsyncedCount => pendingSyncQueue.where((p) => !p.synced).length;

  RouteCheckpoint? get currentCheckpoint {
    for (final cp in checkpoints) {
      if (cp.status == CheckpointStatus.current ||
          cp.status == CheckpointStatus.delayed) {
        return cp;
      }
    }
    return checkpoints.isNotEmpty ? checkpoints.first : null;
  }

  RouteCheckpoint? get nextCheckpoint {
    for (final cp in checkpoints) {
      if (cp.status == CheckpointStatus.upcoming) {
        return cp;
      }
    }
    return null;
  }

  ActiveTrip copyWith({
    int? travelledKm,
    int? speedKmh,
    String? expectedArrival,
    List<RouteCheckpoint>? checkpoints,
    List<TripNotificationEvent>? events,
    List<OfflineSyncPacket>? pendingSyncQueue,
    int? batteryPercent,
    ConnectivityChannel? connectivity,
    bool? isDelayed,
    bool? isSosActive,
    String? lastSyncedLabel,
  }) {
    return ActiveTrip(
      id: id,
      origin: origin,
      destination: destination,
      totalDistanceKm: totalDistanceKm,
      travelledKm: travelledKm ?? this.travelledKm,
      speedKmh: speedKmh ?? this.speedKmh,
      expectedArrival: expectedArrival ?? this.expectedArrival,
      guardians: guardians,
      checkpoints: checkpoints ?? this.checkpoints,
      events: events ?? this.events,
      pendingSyncQueue: pendingSyncQueue ?? this.pendingSyncQueue,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      connectivity: connectivity ?? this.connectivity,
      isDelayed: isDelayed ?? this.isDelayed,
      isSosActive: isSosActive ?? this.isSosActive,
      lastSyncedLabel: lastSyncedLabel ?? this.lastSyncedLabel,
    );
  }
}

/// A Yatri who added the current user as their Abhibhavak.
class FollowedYatri {
  const FollowedYatri({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.avatarColor,
    required this.status,
    this.origin,
    this.destination,
    this.totalDistanceKm = 0,
    this.travelledKm = 0,
    this.speedKmh = 0,
    this.scheduledLabel,
    this.expectedArrival,
    this.lastUpdateText,
    this.batteryPercent,
    this.connectivity = ConnectivityChannel.online,
    this.isSosActive = false,
    this.checkpoints = const [],
    this.events = const [],
    this.trackingLink,
  });

  final String id;
  final String name;
  final String phoneNumber;
  final Color avatarColor;
  final TripStatus status;
  final String? origin;
  final String? destination;
  final int totalDistanceKm;
  final int travelledKm;
  final int speedKmh;
  final String? scheduledLabel;
  final String? expectedArrival;
  final String? lastUpdateText;
  final int? batteryPercent;
  final ConnectivityChannel connectivity;
  final bool isSosActive;
  final List<RouteCheckpoint> checkpoints;
  final List<TripNotificationEvent> events;
  final String? trackingLink;

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  int get distanceLeftKm =>
      (totalDistanceKm - travelledKm).clamp(0, totalDistanceKm);

  double get progress =>
      totalDistanceKm == 0 ? 0 : (travelledKm / totalDistanceKm).clamp(0.0, 1.0);

  String get routeLabel {
    if (origin != null && destination != null) {
      return '$origin to $destination';
    }
    return 'No active trip';
  }
}

/// Completed trip record for Yatri My trips / Abhibhavak History tabs.
class TripHistoryRecord {
  const TripHistoryRecord({
    required this.id,
    required this.personName,
    required this.route,
    required this.dateLabel,
    required this.distanceKm,
  });

  final String id;
  final String personName;
  final String route;
  final String dateLabel;
  final int distanceKm;
}

/// Searchable Nepal highway/intercity destination.
class NepalDestination {
  const NepalDestination({
    required this.city,
    required this.distanceFromKathmanduKm,
    required this.estimatedArrival,
    required this.latitude,
    required this.longitude,
    this.checkpoints = const [],
  });

  final String city;
  final int distanceFromKathmanduKm;
  final String estimatedArrival;
  final double latitude;
  final double longitude;
  final List<String> checkpoints;
}

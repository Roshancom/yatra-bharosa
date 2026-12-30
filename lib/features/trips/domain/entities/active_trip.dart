import '../../../guardians/domain/entities/guardian.dart';
import 'offline_sync_packet.dart';
import 'route_checkpoint.dart';
import 'trip_enums.dart';
import 'trip_notification_event.dart';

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

  double get progress => totalDistanceKm == 0
      ? 0
      : (travelledKm / totalDistanceKm).clamp(0.0, 1.0);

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

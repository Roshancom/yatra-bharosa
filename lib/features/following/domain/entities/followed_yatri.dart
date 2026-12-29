import '../../../trips/domain/entities/route_checkpoint.dart';
import '../../../trips/domain/entities/trip_enums.dart';
import '../../../trips/domain/entities/trip_notification_event.dart';

/// A Yatri who added the current user as their Abhibhavak.
class FollowedYatri {
  const FollowedYatri({
    required this.id,
    required this.name,
    required this.phoneNumber,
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

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  int get distanceLeftKm =>
      (totalDistanceKm - travelledKm).clamp(0, totalDistanceKm);

  double get progress => totalDistanceKm == 0
      ? 0
      : (travelledKm / totalDistanceKm).clamp(0.0, 1.0);

  String get routeLabel {
    if (origin != null && destination != null) {
      return '$origin to $destination';
    }
    return 'No active trip';
  }
}

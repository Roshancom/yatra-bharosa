import 'planned_route.dart';

/// Lifecycle of a recorded trip.
enum TripPhase { recording, paused, completed }

/// Why a trip is paused. Anything but [user] was decided by the app.
enum PauseReason {
  /// The traveller pressed Pause.
  user,

  /// Location permission was withdrawn while recording.
  permissionRevoked,

  /// The phone's location setting was off when recording had to restart.
  locationOff,
}

/// Family sharing of a trip, as known on this phone.
enum ShareState {
  /// Never shared.
  none,

  /// Family members can follow it; points are being uploaded.
  active,

  /// The traveller stopped sharing while offline; sent when back online.
  stopPending,

  /// The trip ended while shared; the server is told when back online.
  endPending,

  /// Sharing has ended on the server.
  stopped;

  /// Access may still be open on the server (sharing not yet confirmed
  /// ended).
  bool get serverAccessOpen =>
      this == active || this == stopPending || this == endPending;
}

/// A trip recorded from the device's GPS.
class RecordedTrip {
  const RecordedTrip({
    required this.id,
    required this.originLabel,
    required this.destinationLabel,
    required this.phase,
    required this.startedAt,
    this.endedAt,
    this.pausedAt,
    this.pauseReason,
    this.pausedTotal = Duration.zero,
    this.segment = 0,
    this.distanceMeters = 0,
    this.pointCount = 0,
    this.lastPointAt,
    this.shareState = ShareState.none,
    this.lastUploadedAt,
    this.planned = const PlannedRoute(),
    this.shareWith = const {},
    this.arrived,
  });

  final String id;
  final String originLabel;
  final String destinationLabel;
  final TripPhase phase;

  /// UTC.
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime? pausedAt;
  final PauseReason? pauseReason;

  /// Time spent paused before the current pause.
  final Duration pausedTotal;
  final int segment;
  final double distanceMeters;
  final int pointCount;
  final DateTime? lastPointAt;
  final ShareState shareState;

  /// When the server last confirmed this trip's points (sharing).
  final DateTime? lastUploadedAt;

  /// Positions, distance and time chosen before the start.
  final PlannedRoute planned;

  /// User ids of the family members last chosen for this trip. A wish, not
  /// access: [shareState] says whether the server granted it.
  final Set<String> shareWith;

  /// Whether the trip ended at its destination. Null while active and for
  /// trips that ended before this was recorded.
  final bool? arrived;

  String get title => '$originLabel to $destinationLabel';

  bool get isActive => phase != TripPhase.completed;

  /// Ended before reaching the destination.
  bool get isIncomplete => phase == TripPhase.completed && arrived == false;

  double get distanceKm => distanceMeters / 1000;

  /// Time spent recording (wall time minus pauses), as of [now].
  Duration movingDuration(DateTime now) {
    final end = endedAt ?? now;
    var paused = pausedTotal;
    final pauseStart = pausedAt;
    if (phase == TripPhase.paused && pauseStart != null) {
      paused += end.difference(pauseStart);
    }
    final moving = end.difference(startedAt) - paused;
    return moving.isNegative ? Duration.zero : moving;
  }

  /// Average speed over the time spent recording, in km/h.
  double averageSpeedKmh(DateTime now) {
    final seconds = movingDuration(now).inMilliseconds / 1000;
    return seconds <= 0 ? 0 : distanceKm / (seconds / 3600);
  }
}

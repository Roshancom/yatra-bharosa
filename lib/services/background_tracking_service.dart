import 'dart:async';

import '../data/models.dart';

/// A single location + device telemetry sample emitted by the background engine.
class BackgroundLocationSample {
  const BackgroundLocationSample({
    required this.travelledKm,
    required this.speedKmh,
    required this.batteryPercent,
    required this.recordedAt,
  });

  final int travelledKm;
  final int speedKmh;
  final int batteryPercent;
  final DateTime recordedAt;
}

/// Interface for background location tracking so native `geolocator` +
/// `flutter_background_service` can replace the local ticker seamlessly.
abstract interface class BackgroundTrackingService {
  Stream<BackgroundLocationSample> get samples;
  bool get isRunning;

  Future<void> start({
    required int initialTravelledKm,
    required int totalDistanceKm,
    required int initialSpeedKmh,
    required int initialBatteryPercent,
  });

  Future<void> stop();

  BackgroundLocationSample stepForward({int kmStep = 14});
}

/// Deterministic background tracking ticker supporting both periodic background
/// updates and manual step-through for testing and demos.
class LocalBackgroundTrackingService implements BackgroundTrackingService {
  final _controller = StreamController<BackgroundLocationSample>.broadcast();
  Timer? _timer;
  bool _running = false;
  int _travelledKm = 0;
  int _totalDistanceKm = 200;
  int _speedKmh = 48;
  int _batteryPercent = 82;

  @override
  Stream<BackgroundLocationSample> get samples => _controller.stream;

  @override
  bool get isRunning => _running;

  @override
  Future<void> start({
    required int initialTravelledKm,
    required int totalDistanceKm,
    required int initialSpeedKmh,
    required int initialBatteryPercent,
  }) async {
    _timer?.cancel();
    _running = true;
    _travelledKm = initialTravelledKm;
    _totalDistanceKm = totalDistanceKm;
    _speedKmh = initialSpeedKmh;
    _batteryPercent = initialBatteryPercent;

    // Periodic background heartbeat every 20 seconds when a trip is active.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!_running) return;
      final sample = stepForward(kmStep: 8);
      _controller.add(sample);
    });
  }

  @override
  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  @override
  BackgroundLocationSample stepForward({int kmStep = 14}) {
    _travelledKm = (_travelledKm + kmStep).clamp(0, _totalDistanceKm);
    final remaining = _totalDistanceKm - _travelledKm;
    _speedKmh = remaining == 0 ? 0 : (42 + ((_travelledKm * 7) % 24));
    _batteryPercent = (_batteryPercent - 4).clamp(5, 100);
    return BackgroundLocationSample(
      travelledKm: _travelledKm,
      speedKmh: _speedKmh,
      batteryPercent: _batteryPercent,
      recordedAt: DateTime.now(),
    );
  }

  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}

/// Evaluates updated checkpoint states and generates smart trip notifications.
class CheckpointEvaluationResult {
  const CheckpointEvaluationResult({
    required this.checkpoints,
    required this.newlyCrossed,
    required this.events,
  });

  final List<RouteCheckpoint> checkpoints;
  final List<RouteCheckpoint> newlyCrossed;
  final List<TripNotificationEvent> events;
}

class TripProgressEvaluator {
  static String formatTimeLabel(DateTime time) {
    final hour24 = time.hour;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final minute = time.minute.toString().padLeft(2, '0');
    final suffix = hour24 >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $suffix';
  }

  static CheckpointEvaluationResult evaluate({
    required ActiveTrip trip,
    required int travelledKm,
    required int batteryPercent,
    required ConnectivityChannel channel,
    required DateTime now,
  }) {
    final timeLabel = formatTimeLabel(now);
    final updated = <RouteCheckpoint>[];
    final newlyCrossed = <RouteCheckpoint>[];
    final events = <TripNotificationEvent>[];

    bool assignedCurrent = false;
    for (final cp in trip.checkpoints) {
      if (travelledKm >= cp.distanceFromOriginKm) {
        final nextCp = cp.copyWith(
          status: CheckpointStatus.passed,
          passedAtLabel: cp.passedAtLabel ?? timeLabel,
        );
        if (cp.status != CheckpointStatus.passed && cp.distanceFromOriginKm > 0) {
          newlyCrossed.add(nextCp);
          events.add(
            TripNotificationEvent(
              id: 'ev-cp-${cp.id}-${now.millisecondsSinceEpoch}',
              type: TripEventType.checkpointCrossed,
              title: 'Checkpoint crossed',
              message: '${nextCp.name} reached at $timeLabel.',
              timestampLabel: timeLabel,
              channel: channel,
              synced: channel == ConnectivityChannel.online,
            ),
          );
        }
        updated.add(nextCp);
      } else if (!assignedCurrent) {
        assignedCurrent = true;
        updated.add(
          cp.copyWith(
            status: trip.isDelayed
                ? CheckpointStatus.delayed
                : CheckpointStatus.current,
          ),
        );
      } else {
        updated.add(cp.copyWith(status: CheckpointStatus.upcoming));
      }
    }

    if (batteryPercent <= 15 && trip.batteryPercent > 15) {
      events.add(
        TripNotificationEvent(
          id: 'ev-bat-${now.millisecondsSinceEpoch}',
          type: TripEventType.lowBattery,
          title: 'Low battery',
          message: "Traveler's phone battery is at $batteryPercent%.",
          timestampLabel: timeLabel,
          channel: channel,
          synced: channel == ConnectivityChannel.online,
        ),
      );
    }

    return CheckpointEvaluationResult(
      checkpoints: updated,
      newlyCrossed: newlyCrossed,
      events: events,
    );
  }
}

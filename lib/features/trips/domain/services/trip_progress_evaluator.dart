import '../entities/active_trip.dart';
import '../entities/route_checkpoint.dart';
import '../entities/trip_enums.dart';
import '../entities/trip_notification_event.dart';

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
        if (cp.status != CheckpointStatus.passed &&
            cp.distanceFromOriginKm > 0) {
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

import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/services/tracking_service.dart';
import '../../domain/tracking/trip_format.dart';
import 'tracking_task_handler.dart';

/// [TrackingServiceController] on an Android foreground service
/// (`flutter_foreground_task`), which keeps recording with the app in the
/// background or swiped away, and shows the ongoing "Recording trip"
/// notification Android requires for background location.
class ForegroundTrackingService implements TrackingServiceController {
  ForegroundTrackingService() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'trip_tracking',
        channelName: 'Trip recording',
        channelDescription: 'Shown while Yatra Bharosa records your trip.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        // Housekeeping tick: refresh the notification, re-check permission.
        eventAction: ForegroundTaskEventAction.repeat(30000),
        // Android 14+ forbids starting location services at boot; the app's
        // own BootReceiver posts a "tap to resume" notification instead.
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowAutoRestart: true,
        // Keep recording when the app is swiped away from recents.
        stopWithTask: false,
      ),
    );
  }

  static const _serviceId = 4107;

  StreamController<TrackingSignal>? _signals;

  @override
  bool get recordsInBackground => true;

  @override
  Future<bool> isRunning() => FlutterForegroundTask.isRunningService;

  @override
  Future<void> start(RecordedTrip trip) async {
    // Android 13+: without this the service still runs, but its notification
    // (with the Pause button) is hidden. Asked once; not a hard requirement.
    final notifications =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notifications != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    await FlutterForegroundTask.saveData(
      key: TrackingPrefs.active,
      value: true,
    );
    await FlutterForegroundTask.saveData(
      key: TrackingPrefs.title,
      value: trip.title,
    );
    final result = await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      serviceTypes: const [ForegroundServiceTypes.location],
      notificationTitle: TripFormat.notificationTitle(trip),
      notificationText: 'Waiting for GPS…',
      notificationButtons: const [
        NotificationButton(id: TrackingActions.pause, text: 'Pause'),
      ],
      notificationInitialRoute: '/yatri/live',
      callback: trackingTaskEntryPoint,
    );
    if (result case ServiceRequestFailure(:final error)) {
      await FlutterForegroundTask.saveData(
        key: TrackingPrefs.active,
        value: false,
      );
      // Already running (for example a double tap) is not a failure.
      if (error is ServiceAlreadyStartedException) return;
      throw TrackingFailure('Tracking service did not start: $error', error);
    }
  }

  @override
  Future<void> stop() async {
    await FlutterForegroundTask.saveData(
      key: TrackingPrefs.active,
      value: false,
    );
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  Stream<TrackingSignal> get signals {
    return (_signals ??= StreamController<TrackingSignal>.broadcast(
      onListen: () => FlutterForegroundTask.addTaskDataCallback(_onData),
      onCancel: () => FlutterForegroundTask.removeTaskDataCallback(_onData),
    )).stream;
  }

  void _onData(Object data) {
    final signal = data is String
        ? TrackingSignal.values.asNameMap()[data]
        : null;
    if (signal != null) _signals?.add(signal);
  }

  @override
  Future<bool> canRunUnrestricted() =>
      FlutterForegroundTask.isIgnoringBatteryOptimizations;

  @override
  Future<void> openBatterySettings() =>
      FlutterForegroundTask.openIgnoreBatteryOptimizationSettings();
}

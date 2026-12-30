import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/app_failure.dart';
import '../../domain/entities/location_fix.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/services/location_service.dart';
import '../../domain/services/tracking_service.dart';
import '../../domain/tracking/trip_recorder.dart';
import '../local/drift_recorded_trip_repository.dart';
import 'geolocator_location_service.dart';
import '../../domain/tracking/trip_format.dart';

/// Entry point of the foreground-service isolate. Must be top-level and kept
/// by the compiler (`vm:entry-point`), as Android starts it by name.
@pragma('vm:entry-point')
void trackingTaskEntryPoint() {
  FlutterForegroundTask.setTaskHandler(TrackingTaskHandler());
}

/// Shared-preference keys, also read by the native `BootReceiver`
/// (android/app/src/main/kotlin/.../BootReceiver.kt). Keep them in sync.
abstract final class TrackingPrefs {
  /// True while a trip is being recorded by the service.
  static const active = 'yb_tracking_active';

  /// Trip title for the "tap to resume" notification after a restart.
  static const title = 'yb_tracking_title';
}

/// Notification button ids.
abstract final class TrackingActions {
  static const pause = 'pause';
}

/// Records GPS points while the trip is in progress, independently of the UI.
///
/// Runs in the service's own isolate with its own database connection. It
/// only ever records for the trip stored as "recording"; the UI changes trip
/// state through the database and by stopping the service.
class TrackingTaskHandler extends TaskHandler {
  TrackingTaskHandler({LocationService? location})
    : _location = location ?? const GeolocatorLocationService();

  final LocationService _location;

  AppDatabase? _db;
  DriftRecordedTripRepository? _repository;
  TripRecorder? _recorder;
  RecordedTrip? _trip;

  StreamSubscription<LocationFix>? _fixes;
  StreamSubscription<bool>? _serviceStatus;
  Future<void> _queue = Future.value();
  bool _locationOff = false;
  bool _stopping = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _log('service started by ${starter.name}');
    try {
      await _start();
    } catch (error, stack) {
      // Nothing can record without the database; stop instead of showing a
      // notification that claims to record. The app pauses the trip on open.
      debugPrint('Tracking service failed to start: $error\n$stack');
      await _stopSelf();
    }
  }

  Future<void> _start() async {
    final db = AppDatabase.open();
    final repository = DriftRecordedTripRepository.device(db);
    _db = db;
    _repository = repository;
    _recorder = TripRecorder(
      repository: repository,
      newId: DriftRecordedTripRepository.newPointId,
    );

    _trip = await repository.currentTrip();
    _log('current trip: ${_trip?.id} ${_trip?.phase.name}');
    if (_trip?.phase != TripPhase.recording) {
      await _stopSelf();
      return;
    }
    _serviceStatus = _location.serviceEnabledChanges().listen(
      _onServiceEnabledChanged,
    );
    _listenToFixes();
    await _refreshNotification();
  }

  /// Debug-build diagnostics only.
  static void _log(String message) {
    if (kDebugMode) debugPrint('TrackingTask: $message');
  }

  void _listenToFixes() {
    _fixes?.cancel();
    _fixes = _location.fixes().listen(
      (fix) => _enqueue(() => _onFix(fix)),
      onError: (Object error) => _enqueue(() => _onLocationError(error)),
    );
  }

  /// Fixes are handled one at a time so points are stored in order.
  void _enqueue(Future<void> Function() task) {
    _queue = _queue.then((_) => task()).catchError((Object e, StackTrace s) {
      debugPrint('Tracking task error: $e\n$s');
    });
  }

  Future<void> _onFix(LocationFix fix) async {
    final trip = _trip;
    final recorder = _recorder;
    if (trip == null || recorder == null || _stopping) return;
    if (_locationOff) {
      _locationOff = false;
      FlutterForegroundTask.sendDataToMain(TrackingSignal.locationOn.name);
    }
    final result = await recorder.record(trip, fix);
    _log('fix ±${fix.accuracyM.round()} m -> ${result.runtimeType}');
    switch (result) {
      case PointStored():
        _trip = await _repository?.trip(trip.id);
        FlutterForegroundTask.sendDataToMain(TrackingSignal.pointRecorded.name);
        await _refreshNotification();
      case NotRecording():
        // Paused or ended from the app, or a new segment began.
        await _reloadTrip();
      case FixRejected():
        break;
    }
  }

  Future<void> _onLocationError(Object error) async {
    _log(
      'location error: ${error is LocationAccessFailure ? error.problem : error}',
    );
    if (error is! LocationAccessFailure) return;
    if (error.problem == LocationAccessProblem.serviceDisabled) {
      if (await _location.checkAccess() == null) {
        // Reported off but actually on (provider hiccup): subscribe again
        // rather than waiting for a switch-on event that will never come.
        await Future<void>.delayed(const Duration(seconds: 5));
        if (!_stopping) _listenToFixes();
        return;
      }
      await _setLocationOff();
      return;
    }
    // Permission withdrawn while recording (Android usually also stops the
    // process; the app then pauses the trip when it next opens).
    await _pauseAndStop(PauseReason.permissionRevoked);
  }

  Future<void> _onServiceEnabledChanged(bool enabled) async {
    if (!enabled) {
      await _setLocationOff();
    } else if (_locationOff) {
      _locationOff = false;
      FlutterForegroundTask.sendDataToMain(TrackingSignal.locationOn.name);
      _listenToFixes();
      await _refreshNotification();
    }
  }

  Future<void> _setLocationOff() async {
    if (_locationOff) return;
    _locationOff = true;
    FlutterForegroundTask.sendDataToMain(TrackingSignal.locationOff.name);
    await _refreshNotification();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _enqueue(() async {
      await _reloadTrip();
      if (_stopping) return;
      final problem = await _location.checkAccess();
      if (problem == LocationAccessProblem.denied ||
          problem == LocationAccessProblem.deniedForever) {
        await _pauseAndStop(PauseReason.permissionRevoked);
        return;
      }
      await _refreshNotification();
    });
  }

  Future<void> _reloadTrip() async {
    final current = _trip == null ? null : await _repository?.trip(_trip!.id);
    if (current == null || current.phase != TripPhase.recording) {
      await _stopSelf();
    } else {
      _trip = current;
    }
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id == TrackingActions.pause) {
      _enqueue(() => _pauseAndStop(PauseReason.user));
    }
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp('/yatri/live');
  }

  Future<void> _pauseAndStop(PauseReason reason) async {
    final trip = _trip;
    if (trip != null && _repository != null) {
      try {
        await _repository!.pauseTrip(
          trip.id,
          reason: reason,
          now: DateTime.now().toUtc(),
        );
      } on AppFailure catch (e) {
        debugPrint('Could not pause trip: $e');
      }
    }
    FlutterForegroundTask.sendDataToMain(TrackingSignal.tripPaused.name);
    await _stopSelf();
  }

  Future<void> _stopSelf() async {
    if (_stopping) return;
    _stopping = true;
    await _fixes?.cancel();
    _fixes = null;
    await FlutterForegroundTask.saveData(
      key: TrackingPrefs.active,
      value: false,
    );
    await FlutterForegroundTask.stopService();
  }

  Future<void> _refreshNotification() async {
    final trip = _trip;
    if (trip == null || _stopping) return;
    await FlutterForegroundTask.updateService(
      notificationTitle: TripFormat.notificationTitle(trip),
      notificationText: _locationOff
          ? 'Location is off. Turn it on to keep recording.'
          : TripFormat.notificationText(trip, DateTime.now().toUtc()),
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _fixes?.cancel();
    await _serviceStatus?.cancel();
    await _queue;
    await _db?.close();
    _db = null;
  }
}

import 'dart:async';

import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/services/tracking_service.dart';

/// Records what the app asked of the background tracker.
class FakeTrackingService implements TrackingServiceController {
  bool running = false;
  bool failNextStart = false;

  /// When set, start waits for it (to see the loading state).
  Completer<void>? gate;
  bool unrestricted = true;
  final started = <RecordedTrip>[];
  int stopCount = 0;
  final _signals = StreamController<TrackingSignal>.broadcast();

  void emit(TrackingSignal signal) => _signals.add(signal);

  @override
  bool recordsInBackground = true;

  @override
  Future<bool> isRunning() async => running;

  @override
  Future<void> start(RecordedTrip trip) async {
    await gate?.future;
    if (failNextStart) {
      failNextStart = false;
      throw const UnexpectedFailure('Tracking service did not start');
    }
    started.add(trip);
    running = true;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    running = false;
  }

  @override
  Stream<TrackingSignal> get signals => _signals.stream;

  @override
  Future<bool> canRunUnrestricted() async => unrestricted;

  @override
  Future<void> openBatterySettings() async {}
}

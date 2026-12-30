import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/data/device/browser_location_service.dart';
import 'package:yatra_bharosa/features/trips/data/device/browser_tracking_service.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/services/tracking_service.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/trip_tracking_coordinator.dart';

final _t0 = DateTime.utc(2026, 12, 29, 8);

Position _position({double metresNorth = 0, int second = 0}) => Position(
  latitude: 27.7 + metresNorth / 111195,
  longitude: 85.3,
  timestamp: _t0.add(Duration(seconds: second)),
  accuracy: 8,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// Behaves like the geolocator web plugin. Everything not overridden throws
/// (UnimplementedError in the base class), as `getLocationAccuracy` does in a
/// real browser.
class _WebGeolocator extends GeolocatorPlatform {
  LocationPermission state = LocationPermission.whileInUse;

  /// The browser's permission state after the prompt.
  LocationPermission? afterPrompt;
  LocationPermission promptResult = LocationPermission.whileInUse;
  int prompts = 0;
  final positions = StreamController<Position>.broadcast();

  @override
  Future<LocationPermission> checkPermission() async => state;

  @override
  Future<LocationPermission> requestPermission() async {
    prompts++;
    state = afterPrompt ?? state;
    return promptResult;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => _position();

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      positions.stream;
}

void main() {
  late _WebGeolocator browser;
  late AppDatabase db;
  late DriftRecordedTripRepository repo;
  late BrowserTrackingService tracker;
  late TripTrackingCoordinator coordinator;
  late List<Object> errors;
  var ids = 0;

  setUp(() {
    final original = GeolocatorPlatform.instance;
    addTearDown(() => GeolocatorPlatform.instance = original);
    GeolocatorPlatform.instance = browser = _WebGeolocator();
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    repo = DriftRecordedTripRepository.forOwner(db, ownerId: 'user-1');
    errors = [];
    tracker = BrowserTrackingService(
      repository: DriftRecordedTripRepository.device(db),
      location: const BrowserLocationService(),
      newId: () => 'point-${ids++}',
      onError: (error, _) => errors.add(error),
    );
    addTearDown(tracker.dispose);
    coordinator = TripTrackingCoordinator(
      repository: repo,
      location: const BrowserLocationService(),
      tracker: tracker,
      clock: () => _t0,
    );
  });

  Future<RecordedTrip> start() =>
      coordinator.start(originLabel: 'Kathmandu', destinationLabel: 'Pokhara');

  /// Emits a position and waits for the tracker to report it stored.
  Future<void> move(double metresNorth, int second) async {
    final stored = tracker.signals.first;
    browser.positions.add(_position(metresNorth: metresNorth, second: second));
    expect(await stored, TrackingSignal.pointRecorded);
  }

  test(
    'a trip starts and records in the page, without Android calls',
    () async {
      final trip = await start();
      expect(await tracker.isRunning(), isTrue);
      await move(0, 0);
      await move(100, 10);
      final saved = (await repo.trip(trip.id))!;
      expect(saved.pointCount, 2);
      expect(saved.distanceMeters, closeTo(100, 1));
      // 0 means "not reported" in the plugin, so no speed is invented.
      expect((await repo.lastPoint(trip.id))!.speedMps, isNull);
      expect(errors, isEmpty);
    },
  );

  test('pause and end stop recording; resume starts a new segment', () async {
    final trip = await start();
    await move(0, 0);
    await coordinator.pause(trip.id);
    expect(await tracker.isRunning(), isFalse);
    expect(browser.positions.hasListener, isFalse);
    expect((await coordinator.resume(trip.id)).segment, 1);
    await move(50, 20);
    await coordinator.end(trip.id);
    expect(await tracker.isRunning(), isFalse);
    expect((await repo.trip(trip.id))!.pointCount, 2);
  });

  test('a page opened again continues the interrupted trip', () async {
    await start();
    await tracker.stop(); // the tab was closed
    final continued = await coordinator.reconcile();
    expect(continued!.segment, 1);
    expect(await tracker.isRunning(), isTrue);
  });

  test('permission withdrawn while recording pauses the trip', () async {
    final trip = await start();
    final signal = tracker.signals.first;
    browser.positions.addError(const PermissionDeniedException('denied'));
    expect(await signal, TrackingSignal.tripPaused);
    final paused = (await repo.trip(trip.id))!;
    expect(paused.phase, TripPhase.paused);
    expect(paused.pauseReason, PauseReason.permissionRevoked);
    expect(await tracker.isRunning(), isFalse);
  });

  test('a missing position is reported and recording goes on', () async {
    await start();
    browser.positions.addError(const PositionUpdateException('no signal'));
    await move(0, 5);
    expect(errors, hasLength(1));
    expect(await tracker.isRunning(), isTrue);
  });

  group('browser permission', () {
    const service = BrowserLocationService();

    test('allowed already: no prompt', () async {
      expect(await service.requestAccess(), isNull);
      expect(browser.prompts, 0);
    });

    test('allowed, though the first position failed', () async {
      browser
        ..state = LocationPermission.denied
        ..promptResult = LocationPermission.deniedForever
        ..afterPrompt = LocationPermission.whileInUse;
      expect(await service.requestAccess(), isNull);
    });

    test('a closed prompt can be asked again; a block cannot', () async {
      browser
        ..state = LocationPermission.denied
        ..promptResult = LocationPermission.deniedForever;
      expect(await service.requestAccess(), LocationAccessProblem.denied);
      browser.afterPrompt = LocationPermission.deniedForever;
      expect(
        await service.requestAccess(),
        LocationAccessProblem.deniedForever,
      );
    });

    test('current position works without a last known one', () async {
      expect((await service.currentFix()).latitude, 27.7);
    });
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/location_fix.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/planned_route.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/track_point_filter.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/trip_recorder.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/trip_tracking_coordinator.dart';

import '../../../fakes/fake_location_service.dart';
import '../../../fakes/fake_tracking_service.dart';

final _t0 = DateTime.utc(2026, 12, 22, 8);

/// Test fix [metresNorth] of a test origin, [seconds] after [_t0].
LocationFix _fix(double metresNorth, int seconds, {double accuracy = 6}) =>
    LocationFix(
      latitude: 27.7 + metresNorth / 111195,
      longitude: 85.3,
      accuracyM: accuracy,
      recordedAt: _t0.add(Duration(seconds: seconds)),
      speedMps: 10,
    );

void main() {
  late AppDatabase db;
  late DriftRecordedTripRepository repo;
  late FakeLocationService location;
  late FakeTrackingService tracker;
  late TripTrackingCoordinator coordinator;
  late DateTime now;
  var ids = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftRecordedTripRepository.forOwner(db, ownerId: 'user-1');
    location = FakeLocationService();
    tracker = FakeTrackingService();
    now = _t0;
    coordinator = TripTrackingCoordinator(
      repository: repo,
      location: location,
      tracker: tracker,
      clock: () => now,
    );
  });
  tearDown(() => db.close());

  Future<RecordedTrip> startTrip() =>
      coordinator.start(originLabel: 'Kathmandu', destinationLabel: 'Pokhara');

  group('TripTrackingCoordinator', () {
    test(
      'start asks for location, stores the trip, starts the tracker',
      () async {
        final trip = await startTrip();
        expect(location.requestCount, 1);
        expect(tracker.started.single.id, trip.id);
        expect(tracker.running, isTrue);
        expect((await repo.currentTrip())!.startedAt, _t0);
      },
    );

    test('start without location permission stores nothing', () async {
      for (final problem in LocationAccessProblem.values) {
        location.problem = problem;
        await expectLater(
          startTrip(),
          throwsA(
            isA<LocationAccessFailure>().having(
              (f) => f.problem,
              'problem',
              problem,
            ),
          ),
        );
      }
      expect(await repo.currentTrip(), isNull);
      expect(tracker.started, isEmpty);
    });

    test('a tracker that fails to start leaves no orphan trip', () async {
      tracker.failNextStart = true;
      await expectLater(startTrip(), throwsA(isA<UnexpectedFailure>()));
      expect(await repo.currentTrip(), isNull);
      // And the next attempt works.
      await startTrip();
      expect(await repo.currentTrip(), isNotNull);
    });

    test(
      'pause stops the tracker; resume restarts it in a new segment',
      () async {
        final trip = await startTrip();
        now = _t0.add(const Duration(minutes: 20));
        final paused = await coordinator.pause(trip.id);
        expect(paused.phase, TripPhase.paused);
        expect(tracker.running, isFalse);

        now = _t0.add(const Duration(minutes: 25));
        final resumed = await coordinator.resume(trip.id);
        expect(resumed.segment, 1);
        expect(tracker.started.last.segment, 1);
        expect(tracker.running, isTrue);
        expect(resumed.pausedTotal, const Duration(minutes: 5));
      },
    );

    test('resume without location keeps the trip paused', () async {
      final trip = await startTrip();
      await coordinator.pause(trip.id);
      location.problem = LocationAccessProblem.deniedForever;
      await expectLater(
        coordinator.resume(trip.id),
        throwsA(isA<LocationAccessFailure>()),
      );
      expect((await repo.trip(trip.id))!.phase, TripPhase.paused);
      expect(tracker.running, isFalse);
    });

    test('end stops the tracker and completes the trip', () async {
      final trip = await startTrip();
      now = _t0.add(const Duration(hours: 1));
      final ended = await coordinator.end(trip.id);
      expect(ended.phase, TripPhase.completed);
      expect(ended.endedAt, now);
      expect(tracker.running, isFalse);
      expect(await repo.currentTrip(), isNull);
    });

    test('arrival: an old point is replaced by a fresh position; an '
        'inaccurate one is not used', () async {
      final trip = await coordinator.start(
        originLabel: 'Kathmandu',
        destinationLabel: 'Pokhara',
        planned: const PlannedRoute(destination: GeoPoint(28.21, 83.99)),
      );
      expect(await coordinator.hasArrived(trip), isNull, reason: 'no GPS');

      LocationFix fix(double accuracyM) => LocationFix(
        latitude: 28.21,
        longitude: 83.99,
        accuracyM: accuracyM,
        recordedAt: now,
      );
      location.fix = fix(900);
      expect(await coordinator.hasArrived(trip), isNull);
      location.fix = fix(12);
      expect(await coordinator.hasArrived(trip), isTrue);

      final unplanned = await repo.endTrip(trip.id, now: now);
      expect(unplanned.isIncomplete, isFalse, reason: 'unknown arrival');
    });

    group('reconcile (app start / return to foreground)', () {
      test('restarts an interrupted recording in a new segment', () async {
        final trip = await startTrip();
        tracker.running = false; // app killed or phone restarted
        final continued = await coordinator.reconcile();
        expect(continued!.segment, trip.segment + 1);
        expect(tracker.running, isTrue);
        expect(tracker.started.last.segment, 1);
      });

      test('pauses with the reason when permission was revoked', () async {
        final trip = await startTrip();
        tracker.running = false;
        location.problem = LocationAccessProblem.denied;
        final result = await coordinator.reconcile();
        expect(result!.phase, TripPhase.paused);
        expect(result.pauseReason, PauseReason.permissionRevoked);
        expect(tracker.started, hasLength(1), reason: 'not restarted');
        expect(
          (await repo.trip(trip.id))!.pauseReason,
          PauseReason.permissionRevoked,
        );
      });

      test('pauses with locationOff when GPS is switched off', () async {
        await startTrip();
        tracker.running = false;
        location.problem = LocationAccessProblem.serviceDisabled;
        expect(
          (await coordinator.reconcile())!.pauseReason,
          PauseReason.locationOff,
        );
      });

      test('leaves a running tracker alone', () async {
        await startTrip();
        await coordinator.reconcile();
        expect(tracker.started, hasLength(1));
      });

      test('stops a tracker that has no recording trip', () async {
        final trip = await startTrip();
        await repo.pauseTrip(trip.id, reason: PauseReason.user, now: now);
        tracker.running = true;
        await coordinator.reconcile();
        expect(tracker.running, isFalse);
      });
    });
  });

  group('TripRecorder', () {
    late TripRecorder recorder;
    setUp(() {
      recorder = TripRecorder(repository: repo, newId: () => 'point-${ids++}');
    });

    test('records a drive: filters noise and sums distance', () async {
      final trip = await startTrip();
      final fixes = [
        _fix(0, 0), // first point
        _fix(2, 5), // jitter: dropped
        _fix(100, 10), // moved 100 m
        _fix(100, 12, accuracy: 120), // inaccurate: dropped
        _fix(250, 20), // moved 150 m
        _fix(5000, 25), // impossible jump: dropped
        _fix(250, 18), // older than the last point: dropped
        _fix(400, 30), // moved 150 m
      ];
      final results = [for (final f in fixes) await recorder.record(trip, f)];
      expect(results.whereType<PointStored>(), hasLength(4));
      expect(results.whereType<FixRejected>().map((r) => r.reason), [
        RejectReason.stationary,
        RejectReason.inaccurate,
        RejectReason.impossibleJump,
        RejectReason.outOfOrder,
      ]);
      final stored = (await repo.trip(trip.id))!;
      expect(stored.pointCount, 4);
      expect(stored.distanceMeters, closeTo(400, 0.5));
      final points = await repo.watchPoints(trip.id).first;
      expect(points.map((p) => p.id), [
        'point-0',
        'point-1',
        'point-2',
        'point-3',
      ]);
      expect(points.first.speedMps, 10);
    });

    test('does not record while paused and never spans a pause', () async {
      final trip = await startTrip();
      await recorder.record(trip, _fix(0, 0));
      await recorder.record(trip, _fix(100, 10));

      final paused = await coordinator.pause(trip.id);
      expect(await recorder.record(paused, _fix(200, 20)), isA<NotRecording>());
      // The tracker still holding the old trip state is refused by storage.
      expect(await recorder.record(trip, _fix(300, 30)), isA<NotRecording>());

      final resumed = await coordinator.resume(trip.id);
      // 5 km away after the pause: kept as the first point of segment 1, with
      // no distance added for the gap.
      final first = await recorder.record(resumed, _fix(5000, 600));
      expect(first, isA<PointStored>());
      expect((first as PointStored).distanceDeltaM, 0);
      await recorder.record(resumed, _fix(5100, 610));

      final stored = (await repo.trip(trip.id))!;
      expect(stored.distanceMeters, closeTo(200, 0.5));
      expect(stored.pointCount, 4);
    });

    test('resumes from the stored last point after a restart', () async {
      final trip = await startTrip();
      await recorder.record(trip, _fix(0, 0));
      // A fresh recorder (new service process) continues from storage.
      final again = TripRecorder(
        repository: repo,
        newId: () => 'point-${ids++}',
      );
      final result = await again.record(trip, _fix(100, 10));
      expect((result as PointStored).distanceDeltaM, closeTo(100, 0.5));
    });
  });
}

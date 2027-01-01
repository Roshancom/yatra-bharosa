import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/planned_route.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';

final _t0 = DateTime.utc(2026, 12, 22, 8);
DateTime _at(int minutes) => _t0.add(Duration(minutes: minutes));

void main() {
  late AppDatabase db;
  late DriftRecordedTripRepository sita;
  late DriftRecordedTripRepository ram;
  late DriftRecordedTripRepository device;
  var pointIds = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sita = DriftRecordedTripRepository.forOwner(db, ownerId: 'user-sita');
    ram = DriftRecordedTripRepository.forOwner(db, ownerId: 'user-ram');
    device = DriftRecordedTripRepository.device(db);
  });
  tearDown(() => db.close());

  TrackPoint point(
    RecordedTrip trip, {
    required int second,
    int? segment,
    double lat = 27.7,
  }) => TrackPoint(
    id: 'pt-${pointIds++}',
    tripId: trip.id,
    segment: segment ?? trip.segment,
    recordedAt: _t0.add(Duration(seconds: second)),
    latitude: lat,
    longitude: 85.3,
    accuracyM: 6,
    speedMps: 12,
  );

  Future<RecordedTrip> start([DriftRecordedTripRepository? repo]) =>
      (repo ?? sita).startTrip(
        originLabel: ' Kathmandu ',
        destinationLabel: 'Pokhara',
        now: _t0,
      );

  test('starts a trip in the recording phase with trimmed labels', () async {
    final trip = await start();
    expect(trip.phase, TripPhase.recording);
    expect(trip.title, 'Kathmandu to Pokhara');
    expect(trip.startedAt, _t0);
    expect(trip.segment, 0);
    expect(await sita.currentTrip(), isNotNull);
  });

  test('stores the plan and the chosen family; both are optional', () async {
    const planned = PlannedRoute(
      origin: GeoPoint(27.71, 85.32),
      destination: GeoPoint(28.21, 83.99),
      distanceMeters: 199400.5,
      duration: Duration(hours: 4, minutes: 39),
    );
    final trip = await sita.startTrip(
      originLabel: 'Kathmandu',
      destinationLabel: 'Pokhara',
      now: _t0,
      planned: planned,
      shareWith: {'aama-id', 'dai-id'},
    );
    expect(trip.planned, planned);
    expect(trip.shareWith, {'aama-id', 'dai-id'});

    await sita.setShareState(trip.id, ShareState.active, shareWith: {'dai-id'});
    expect((await sita.trip(trip.id))!.shareWith, {'dai-id'});
    await sita.setShareState(trip.id, ShareState.stopped);
    expect((await sita.trip(trip.id))!.shareWith, {'dai-id'});

    await sita.endTrip(trip.id, now: _at(5));
    final byName = await start();
    expect(byName.planned, const PlannedRoute());
    expect(byName.shareWith, isEmpty);
  });

  test('allows only one active trip per phone', () async {
    await start();
    await expectLater(
      start(),
      throwsA(
        isA<ConflictFailure>().having(
          (f) => f.code,
          'code',
          ConflictFailure.activeTripExists,
        ),
      ),
    );
    // Also for another account: there is one GPS recorder per phone.
    await expectLater(start(ram), throwsA(isA<ConflictFailure>()));
  });

  test('rejects empty labels and starting without a signed-in user', () async {
    await expectLater(
      sita.startTrip(originLabel: ' ', destinationLabel: 'X', now: _t0),
      throwsA(isA<ValidationFailure>()),
    );
    final nobody = DriftRecordedTripRepository.forOwner(db, ownerId: null);
    await expectLater(
      nobody.startTrip(originLabel: 'A', destinationLabel: 'B', now: _t0),
      throwsA(isA<SessionExpiredFailure>()),
    );
  });

  test('pause, resume and end keep timestamps and moving time right', () async {
    final trip = await start();
    final paused = await sita.pauseTrip(
      trip.id,
      reason: PauseReason.user,
      now: _at(30),
    );
    expect(paused.phase, TripPhase.paused);
    expect(paused.pausedAt, _at(30));
    expect(paused.pauseReason, PauseReason.user);
    expect(paused.movingDuration(_at(50)), const Duration(minutes: 30));

    // Pausing twice is harmless (the notification and the app can race).
    await sita.pauseTrip(trip.id, reason: PauseReason.user, now: _at(31));

    final resumed = await sita.resumeTrip(trip.id, now: _at(40));
    expect(resumed.phase, TripPhase.recording);
    expect(resumed.segment, 1, reason: 'new line after a pause');
    expect(resumed.pausedTotal, const Duration(minutes: 10));
    expect(resumed.pausedAt, isNull);
    expect(resumed.pauseReason, isNull);

    await sita.pauseTrip(trip.id, reason: PauseReason.user, now: _at(70));
    final ended = await sita.endTrip(trip.id, now: _at(80));
    expect(ended.phase, TripPhase.completed);
    expect(ended.startedAt, _t0);
    expect(ended.endedAt, _at(80));
    expect(ended.pausedTotal, const Duration(minutes: 20));
    expect(ended.movingDuration(_at(999)), const Duration(minutes: 60));
    expect(await sita.currentTrip(), isNull);

    // Ended trips cannot be resumed.
    await expectLater(
      sita.resumeTrip(trip.id, now: _at(90)),
      throwsA(isA<ConflictFailure>()),
    );
  });

  test('how the trip ended is stored and survives sharing updates', () async {
    final trip = await start();
    expect(trip.arrived, isNull);
    await sita.endTrip(trip.id, now: _at(80), arrived: false);
    await device.setShareState(trip.id, ShareState.stopped);
    // A new repository reads it from the database, as after a restart.
    final again = DriftRecordedTripRepository.forOwner(
      db,
      ownerId: 'user-sita',
    );
    expect((await again.trip(trip.id))!.isIncomplete, isTrue);
    // Ending twice does not change the answer.
    await sita.endTrip(trip.id, now: _at(81), arrived: true);
    expect((await again.trip(trip.id))!.isIncomplete, isTrue);
  });

  test('appendPoint accumulates distance and keeps points in order', () async {
    final trip = await start();
    expect(
      await sita.appendPoint(point(trip, second: 0), distanceDeltaM: 0),
      isTrue,
    );
    expect(
      await sita.appendPoint(point(trip, second: 10), distanceDeltaM: 120.5),
      isTrue,
    );
    // Older than the last stored point: refused (chronological order).
    expect(
      await sita.appendPoint(point(trip, second: 5), distanceDeltaM: 50),
      isFalse,
    );

    final stored = (await sita.trip(trip.id))!;
    expect(stored.distanceMeters, 120.5);
    expect(stored.pointCount, 2);
    expect(stored.lastPointAt, _t0.add(const Duration(seconds: 10)));

    final points = await sita.watchPoints(trip.id).first;
    expect(points.map((p) => p.recordedAt.second), [0, 10]);
    expect(points.first.speedMps, 12);
    expect((await sita.lastPoint(trip.id))!.recordedAt.second, 10);
  });

  test(
    'appendPoint refuses points while paused or for an old segment',
    () async {
      final trip = await start();
      await sita.pauseTrip(trip.id, reason: PauseReason.user, now: _at(1));
      expect(
        await sita.appendPoint(point(trip, second: 100), distanceDeltaM: 10),
        isFalse,
      );
      final resumed = await sita.resumeTrip(trip.id, now: _at(2));
      // A late fix from before the pause (segment 0) is dropped.
      expect(
        await sita.appendPoint(
          point(trip, second: 130, segment: 0),
          distanceDeltaM: 10,
        ),
        isFalse,
      );
      expect(
        await sita.appendPoint(point(resumed, second: 140), distanceDeltaM: 0),
        isTrue,
      );
      final stored = (await sita.trip(trip.id))!;
      expect(stored.pointCount, 1);
      expect(stored.distanceMeters, 0);
    },
  );

  test('a point id is stored only once', () async {
    final trip = await start();
    final p = point(trip, second: 1);
    await sita.appendPoint(p, distanceDeltaM: 0);
    final again = TrackPoint(
      id: p.id,
      tripId: p.tripId,
      segment: p.segment,
      recordedAt: p.recordedAt.add(const Duration(seconds: 5)),
      latitude: p.latitude,
      longitude: p.longitude,
      accuracyM: p.accuracyM,
    );
    await expectLater(
      sita.appendPoint(again, distanceDeltaM: 5),
      throwsA(isA<LocalStorageFailure>()),
    );
    // The transaction rolled back: no distance was added.
    expect((await sita.trip(trip.id))!.distanceMeters, 0);
  });

  test('each account sees only its own trips; the device sees all', () async {
    final trip = await start();
    await sita.appendPoint(point(trip, second: 1), distanceDeltaM: 0);

    expect(await ram.currentTrip(), isNull);
    expect(await ram.trip(trip.id), isNull);
    expect(await ram.watchPoints(trip.id).first, isEmpty);
    expect(await ram.lastPoint(trip.id), isNull);

    expect((await device.currentTrip())!.id, trip.id);

    await sita.endTrip(trip.id, now: _at(5));
    expect(await sita.watchCompletedTrips().first, hasLength(1));
    expect(await ram.watchCompletedTrips().first, isEmpty);

    final signedOut = DriftRecordedTripRepository.forOwner(db, ownerId: null);
    expect(await signedOut.watchCompletedTrips().first, isEmpty);
  });

  test('history is newest first and excludes the active trip', () async {
    final first = await start();
    await sita.endTrip(first.id, now: _at(10));
    final second = await sita.startTrip(
      originLabel: 'Pokhara',
      destinationLabel: 'Butwal',
      now: _at(60),
    );
    await sita.endTrip(second.id, now: _at(90));
    await sita.startTrip(
      originLabel: 'Butwal',
      destinationLabel: 'Lumbini',
      now: _at(120),
    );

    final history = await sita.watchCompletedTrips().first;
    expect(history.map((t) => t.destinationLabel), ['Butwal', 'Pokhara']);
  });

  test('startNewSegment and discardTrip', () async {
    final trip = await start();
    expect((await sita.startNewSegment(trip.id)).segment, 1);
    await sita.appendPoint(
      point(trip, second: 1, segment: 1),
      distanceDeltaM: 0,
    );
    await sita.discardTrip(trip.id);
    expect(await sita.trip(trip.id), isNull);
    final orphans = await db.select(db.localLocationPoints).get();
    expect(orphans, isEmpty, reason: 'points are deleted with their trip');
  });

  test('watchers see changes made through another connection', () async {
    final trip = await start();
    final seen = <int>[];
    final sub = sita.watchTrip(trip.id).listen((t) => seen.add(t!.pointCount));
    await pumpEventQueue();

    // Simulate the tracking-service isolate writing without telling us.
    await db.customUpdate(
      'UPDATE local_trips SET point_count = 7 WHERE id = ?',
      variables: [Variable.withString(trip.id)],
    );
    await pumpEventQueue();
    expect(seen.last, 0, reason: 'not notified yet');

    sita.notifyExternalChange();
    await pumpEventQueue();
    expect(seen.last, 7);
    await sub.cancel();
  });

  group('sharing upload bookkeeping', () {
    test('share state round-trips and lists only trips with work', () async {
      final trip = await start();
      expect(trip.shareState, ShareState.none);
      expect(await sita.tripsWithShareWork(), isEmpty);

      await sita.setShareState(trip.id, ShareState.active);
      expect((await sita.trip(trip.id))!.shareState, ShareState.active);
      expect((await sita.tripsWithShareWork()).single.id, trip.id);

      await sita.setShareState(trip.id, ShareState.stopPending);
      expect(
        (await sita.tripsWithShareWork()).single.shareState,
        ShareState.stopPending,
      );
      await sita.setShareState(trip.id, ShareState.stopped);
      expect(await sita.tripsWithShareWork(), isEmpty);
    });

    test('another account neither sees nor changes the sharing', () async {
      final trip = await start();
      await sita.setShareState(trip.id, ShareState.active);
      expect(await ram.tripsWithShareWork(), isEmpty);
      await ram.setShareState(trip.id, ShareState.stopped);
      expect((await sita.trip(trip.id))!.shareState, ShareState.active);
      await sita.appendPoint(point(trip, second: 1), distanceDeltaM: 0);
      expect(await ram.pendingPoints(trip.id), isEmpty);
    });

    test(
      'pending points are oldest first; only confirmed ids are marked',
      () async {
        final trip = await start();
        final early = point(trip, second: 10);
        final late_ = point(trip, second: 20);
        final mid = point(trip, second: 15);
        for (final p in [early, mid, late_]) {
          await sita.appendPoint(p, distanceDeltaM: 0);
        }
        final counts = <int>[];
        final sub = sita.watchPendingPointCount(trip.id).listen(counts.add);

        expect(
          [for (final p in await sita.pendingPoints(trip.id)) p.id],
          [early.id, mid.id, late_.id],
        );
        expect(
          [for (final p in await sita.pendingPoints(trip.id, limit: 2)) p.id],
          [early.id, mid.id],
        );

        final at = _at(5);
        await sita.markPointsUploaded(
          trip.id,
          [early.id],
          at,
          rejectedIds: [mid.id],
        );
        expect(
          [for (final p in await sita.pendingPoints(trip.id)) p.id],
          [late_.id],
        );
        expect((await sita.trip(trip.id))!.lastUploadedAt, at);

        await pumpEventQueue();
        expect(counts.first, 3);
        expect(counts.last, 1);
        await sub.cancel();
      },
    );
  });
}

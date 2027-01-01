import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/trip_share_sync.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';

import '../../../fakes/fake_family.dart';
import '../../../fakes/fake_recorded_trip_repository.dart';

final _t0 = DateTime.utc(2026, 12, 22, 8);
const _offline = NetworkFailure('SocketException');

void main() {
  late FakeRecordedTripRepository store;
  late FakeTripSharingRemote server;
  late TripShareSync sync;
  var ids = 0;

  setUp(() {
    store = FakeRecordedTripRepository();
    server = FakeTripSharingRemote();
    sync = TripShareSync(
      store: store,
      remote: server,
      clock: () => _t0.add(const Duration(hours: 1)),
      batchSize: 3,
    );
  });
  tearDown(() => sync.dispose());

  Future<RecordedTrip> startTrip() => store.startTrip(
    originLabel: 'Kathmandu',
    destinationLabel: 'Pokhara',
    now: _t0,
  );

  Future<List<TrackPoint>> record(RecordedTrip trip, int count) async {
    final points = <TrackPoint>[];
    for (var i = 0; i < count; i++) {
      final p = TrackPoint(
        id: 'p${ids++}',
        tripId: trip.id,
        segment: 0,
        recordedAt: _t0.add(Duration(seconds: ids)),
        latitude: 27.7,
        longitude: 85.3,
        accuracyM: 5,
      );
      await store.appendPoint(p, distanceDeltaM: 10);
      points.add(p);
    }
    return points;
  }

  Future<RecordedTrip> current(String id) async => (await store.trip(id))!;

  test('sharing needs the server; afterwards all points are uploaded in '
      'order, in batches', () async {
    final trip = await startTrip();
    final points = await record(trip, 7);

    await sync.startSharing(trip, {'mother'});
    await sync.syncNow();

    expect(server.shares[trip.id], {'mother'});
    expect((await current(trip.id)).shareState, ShareState.active);
    expect(server.uploaded.keys, [for (final p in points) p.id]);
    expect(server.calls.where((c) => c == 'upload'), hasLength(3));
    expect(await store.pendingPoints(trip.id), isEmpty);
    expect((await current(trip.id)).lastUploadedAt, isNotNull);
  });

  test(
    'a failed share changes nothing locally; the trip keeps recording',
    () async {
      final trip = await startTrip();
      server.failWith = _offline;
      await expectLater(
        sync.startSharing(trip, {'mother'}),
        throwsA(isA<NetworkFailure>()),
      );
      expect((await current(trip.id)).shareState, ShareState.none);
      expect((await current(trip.id)).phase, TripPhase.recording);
    },
  );

  test('cannot share with nobody or share an ended trip', () async {
    final trip = await startTrip();
    expect(
      () => sync.startSharing(trip, {}),
      throwsA(isA<ValidationFailure>()),
    );
    final ended = await store.endTrip(trip.id, now: _t0);
    expect(
      () => sync.startSharing(ended, {'mother'}),
      throwsA(isA<ValidationFailure>()),
    );
    expect(server.calls, isEmpty);
  });

  test(
    'offline points wait on the phone and are sent once, when back online',
    () async {
      final trip = await startTrip();
      await sync.startSharing(trip, {'mother'});
      await sync.syncNow();

      server.failWith = _offline;
      final offlinePoints = await record(trip, 4);
      await sync.syncNow();
      expect(await store.pendingPoints(trip.id), hasLength(4));
      expect(sync.reports[trip.id]!.failure, isA<NetworkFailure>());

      server.failWith = null;
      await sync.syncNow();
      expect(sync.reports[trip.id]!.ok, isTrue);
      expect(await store.pendingPoints(trip.id), isEmpty);
      expect(server.uploaded.keys, containsAll(offlinePoints.map((p) => p.id)));

      // Nothing is sent twice.
      final uploads = server.calls.where((c) => c == 'upload').length;
      await sync.syncNow();
      expect(server.calls.where((c) => c == 'upload').length, uploads);
    },
  );

  test(
    'stop sharing works offline and is sent later; no uploads after it',
    () async {
      final trip = await startTrip();
      await sync.startSharing(trip, {'mother'});
      await sync.syncNow();

      server.failWith = _offline;
      await sync.stopSharing(trip.id);
      expect((await current(trip.id)).shareState, ShareState.stopPending);
      expect(await sync.isSettled(), isFalse);

      await record(trip, 2);
      server.failWith = null;
      await sync.syncNow();
      expect(server.shares[trip.id], isEmpty);
      expect((await current(trip.id)).shareState, ShareState.stopped);
      expect(await sync.isSettled(), isTrue);
      expect(server.calls.last, 'stop');
      expect(
        server.uploaded,
        isEmpty,
        reason: 'points after stop stay private',
      );
    },
  );

  test('stopped offline, then ended offline: access is revoked, not left '
      'open by ending', () async {
    final trip = await startTrip();
    await sync.startSharing(trip, {'mother'});
    await sync.syncNow();
    server.failWith = const NetworkFailure('offline');
    await sync.stopSharing(trip.id);
    await store.endTrip(trip.id, now: _t0.add(const Duration(minutes: 30)));

    server.failWith = null;
    await sync.syncNow();
    expect(server.shares[trip.id], isEmpty);
    expect(server.calls.sublist(server.calls.length - 2), ['stop', 'end']);
    expect(await sync.isSettled(), isTrue);
  });

  test('ending a shared trip sends its last points, then ends it on the '
      'server', () async {
    final trip = await startTrip();
    await sync.startSharing(trip, {'mother'});
    await sync.syncNow();
    final last = await record(trip, 2);
    await store.endTrip(
      trip.id,
      now: _t0.add(const Duration(minutes: 30)),
      arrived: false,
    );

    expect(await sync.isSettled(), isFalse);
    await sync.syncNow();

    expect(server.uploaded.keys, containsAll(last.map((p) => p.id)));
    expect(server.ended, {trip.id});
    expect(server.incomplete, {trip.id});
    expect(server.calls.last, 'end');
    expect(server.shares[trip.id], {'mother'}, reason: 'a past trip now');
    expect((await current(trip.id)).shareState, ShareState.stopped);
    expect(await sync.isSettled(), isTrue);
  });

  test(
    'points the server refuses are set aside and do not block later ones',
    () async {
      final trip = await startTrip();
      final points = await record(trip, 5);
      server.refuse.add(points.first.id);
      await sync.startSharing(trip, {'mother'});
      await sync.syncNow();

      expect(store.uploadStatus[points.first.id], 'rejected');
      expect(server.uploaded.keys, [for (final p in points.skip(1)) p.id]);
      expect(await store.pendingPoints(trip.id), isEmpty);
    },
  );

  test(
    'a trip unknown to the server (other account) stops being shared',
    () async {
      final trip = await startTrip();
      await store.setShareState(trip.id, ShareState.stopPending);
      server.failWith = const NotFoundFailure('YB_TRIP_NOT_FOUND');
      await sync.syncNow();
      expect((await current(trip.id)).shareState, ShareState.stopped);
    },
  );

  test('calls during a pass are merged into one more pass', () async {
    final trip = await startTrip();
    await record(trip, 2);
    await store.setShareState(trip.id, ShareState.active);
    final a = sync.syncNow();
    final b = sync.syncNow();
    final c = sync.syncNow();
    await Future.wait([a, b, c]);
    expect(server.uploaded, hasLength(2));
    expect(server.calls.where((c) => c == 'upload'), hasLength(1));
  });

  group('intermittent connectivity', () {
    test('a lost response is retried without storing anything twice', () async {
      final trip = await startTrip();
      final points = await record(trip, 3);
      await store.setShareState(trip.id, ShareState.active);
      server.loseResponseOnUploadCalls.add(1);

      final first = await sync.syncNow();
      expect(first.failure, isA<NetworkFailure>());
      // The server stored them, but the phone could not know.
      expect(server.uploaded, hasLength(3));
      expect(await store.pendingPoints(trip.id), hasLength(3));

      final second = await sync.syncNow();
      expect(second.ok, isTrue);
      expect(await store.pendingPoints(trip.id), isEmpty);
      expect(server.storedOrder, [for (final p in points) p.id]);
      expect(server.sendCount.values, everyElement(2));
    });

    test('a failure part-way through a backlog keeps what was confirmed and '
        'continues from the oldest point left', () async {
      final trip = await startTrip();
      final points = await record(trip, 8); // batches of 3: 3 + 3 + 2
      await store.setShareState(trip.id, ShareState.active);
      server.failUploadCalls.add(2);

      expect((await sync.syncNow()).failure, isA<NetworkFailure>());
      expect(server.uploaded, hasLength(3));
      expect(
        [for (final p in await store.pendingPoints(trip.id)) p.id],
        [for (final p in points.skip(3)) p.id],
      );

      expect((await sync.syncNow()).ok, isTrue);
      expect(server.storedOrder, [
        for (final p in points) p.id,
      ], reason: 'arrival order is recording order');
      expect(server.sendCount.values, everyElement(1));
    });

    test('a backlog larger than one pass reports more work; an ended trip is '
        'ended on the server only after its last point', () async {
      final small = TripShareSync(
        store: store,
        remote: server,
        batchSize: 2,
        maxBatchesPerTrip: 2,
      );
      addTearDown(small.dispose);
      final trip = await startTrip();
      await record(trip, 7);
      await store.setShareState(trip.id, ShareState.active);
      await store.endTrip(trip.id, now: _t0.add(const Duration(hours: 1)));

      final first = await small.syncNow();
      expect(first.moreWork, isTrue);
      expect(server.uploaded, hasLength(4));
      expect(server.ended, isEmpty);

      final second = await small.syncNow();
      expect(second.moreWork, isFalse);
      expect(server.uploaded, hasLength(7));
      expect(server.ended, {trip.id});
      expect(server.calls.last, 'end');
    });

    test('the last confirmed upload time survives failures', () async {
      final trip = await startTrip();
      await record(trip, 2);
      await store.setShareState(trip.id, ShareState.active);
      await sync.syncNow();
      final confirmed = (await current(trip.id)).lastUploadedAt;
      expect(confirmed, isNotNull);

      server.failWith = _offline;
      await record(trip, 2);
      await sync.syncNow();
      expect((await current(trip.id)).lastUploadedAt, confirmed);
    });
  });
}

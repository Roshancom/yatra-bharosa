/// Offline-to-online workflow, end to end on the phone side:
/// real SQLite file (closed and reopened = app restart), real
/// DriftRecordedTripRepository, TripShareSync and SyncScheduler; the server
/// is a fake with the same id/ordering rules as the SQL RPCs, plus switches
/// for no network, failed calls and lost responses. The SQL side of the same
/// rules is tested in supabase/tests/family_sharing_rls_test.sql.
library;

import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/family/domain/entities/shared_trip.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_scheduler.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_status.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/trip_share_sync.dart';
import 'package:yatra_bharosa/features/family/presentation/controllers/shared_trip_controllers.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';

import '../fakes/fake_connectivity_monitor.dart';
import '../fakes/fake_family.dart';

const _owner = 'traveller-1';

/// The phone side of the app, as created at app start.
class _App {
  _App(File file, this.server, this.network)
    : db = AppDatabase(NativeDatabase(file)) {
    repo = DriftRecordedTripRepository.forOwner(db, ownerId: _owner);
    sync = TripShareSync(store: repo, remote: server, batchSize: 25);
    scheduler = SyncScheduler(
      sync: sync.syncNow,
      connectivity: network,
      random: Random(3),
      debounce: const Duration(milliseconds: 10),
      baseRetry: const Duration(milliseconds: 20),
      maxRetry: const Duration(milliseconds: 150),
      pollEvery: const Duration(seconds: 5),
    );
  }

  final AppDatabase db;
  final FakeTripSharingRemote server;
  final FakeConnectivityMonitor network;
  late final DriftRecordedTripRepository repo;
  late final TripShareSync sync;
  late final SyncScheduler scheduler;

  Future<void> close() async {
    scheduler.dispose();
    sync.dispose();
    await db.close();
  }
}

/// Waits (real time) until [condition] holds.
Future<void> _until(
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(end)) fail('timed out waiting');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory dir;
  late File file;
  late FakeTripSharingRemote server;
  late FakeConnectivityMonitor network;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('yb_offline_sync');
    file = File('${dir.path}/app.sqlite');
    server = FakeTripSharingRemote();
    network = FakeConnectivityMonitor();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('30 minutes without internet, an app restart, a flaky reconnection: '
      'every point arrives once, in order, and family never sees a stale '
      'position as live', () async {
    // Positions are timed relative to now so freshness can be judged.
    // Millisecond precision, as GPS fixes have (and SQLite stores).
    final t0 = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
      isUtc: true,
    ).subtract(const Duration(minutes: 35));
    var seq = 0;
    TrackPoint fix(RecordedTrip trip, Duration at) => TrackPoint(
      id: DriftRecordedTripRepository.newPointId(),
      tripId: trip.id,
      segment: trip.segment,
      recordedAt: t0.add(at),
      // Test coordinates only.
      latitude: 27.7 + (seq++) * 0.0005,
      longitude: 85.3,
      accuracyM: 8,
      speedMps: 11,
    );

    // --- Online: start, share, record 2 minutes -----------------------------
    var app = _App(file, server, network);
    await app.scheduler.start();
    final trip = await app.repo.startTrip(
      originLabel: 'Kathmandu',
      destinationLabel: 'Pokhara',
      now: t0,
    );
    await app.sync.startSharing(trip, {'guardian-1'});
    final online = <TrackPoint>[];
    for (var s = 0; s <= 120; s += 15) {
      final p = fix(trip, Duration(seconds: s));
      await app.repo.appendPoint(p, distanceDeltaM: 100);
      online.add(p);
      app.scheduler.requestSync();
    }
    await _until(() async => server.uploaded.length == online.length);
    expect(app.scheduler.status.state, SyncState.idle);

    // --- No internet for 30 minutes: tracking continues locally -------------
    network.online = false;
    server.failWith = const NetworkFailure('no route to host');
    final offline = <TrackPoint>[];
    for (var s = 135; s <= 120 + 30 * 60; s += 15) {
      final p = fix(trip, Duration(seconds: s));
      expect(await app.repo.appendPoint(p, distanceDeltaM: 100), isTrue);
      offline.add(p);
      app.scheduler.requestSync();
    }
    expect(offline, hasLength(120));
    await _until(() async => app.scheduler.status.state == SyncState.offline);
    expect(app.scheduler.status.networkAvailable, isFalse);
    expect(await app.repo.pendingPoints(trip.id, limit: 500), hasLength(120));
    // The family's view is frozen at the last point that reached the server.
    expect(server.lastPoint!.id, online.last.id);

    // --- App restart while still offline -------------------------------------
    await app.close();
    app = _App(file, server, network);
    await app.scheduler.start();
    final pending = await app.repo.pendingPoints(trip.id, limit: 500);
    expect(
      [for (final p in pending) p.id],
      [for (final p in offline) p.id],
      reason: 'unsent points survive the restart, in order',
    );
    expect(
      [for (final p in pending) p.recordedAt],
      [for (final p in offline) p.recordedAt],
      reason: 'original timestamps are kept',
    );
    expect((await app.repo.trip(trip.id))!.shareState, ShareState.active);

    // --- Connection returns, but flaky ---------------------------------------
    server
      ..failWith = null
      ..failUploadCalls.add(server.uploadCalls + 2)
      ..loseResponseOnUploadCalls.add(server.uploadCalls + 4);
    final snapshotsBefore = server.snapshots.length;
    network.online = true;

    await _until(() async => (await app.repo.pendingPoints(trip.id)).isEmpty);
    await _until(() async => app.scheduler.status.state == SyncState.idle);

    // Every point once, in recording order, despite retries.
    final all = [...online, ...offline];
    expect(server.storedOrder, [for (final p in all) p.id]);
    expect(server.uploaded, hasLength(all.length));
    expect(
      server.sendCount.values.where((n) => n > 1),
      isNotEmpty,
      reason: 'the lost response caused a re-send',
    );
    expect(server.lastPoint!.id, offline.last.id);

    // Status on the phone.
    final synced = (await app.repo.trip(trip.id))!;
    expect(synced.lastUploadedAt, isNotNull);
    expect(app.scheduler.status.lastSuccessAt, isNotNull);
    expect(app.scheduler.status.consecutiveFailures, 0);
    expect(app.scheduler.status.lastFailure, isNull);

    // What the family could see while the backlog was arriving: the first
    // batch after reconnecting carried a ~25-minute-old position. It must
    // read as "catching up", never as live.
    final catchUp = server.snapshots[snapshotsBefore];
    final view = SharedTripView(
      trip: SharedTrip(
        id: trip.id,
        travellerId: _owner,
        originLabel: 'Kathmandu',
        destinationLabel: 'Pokhara',
        status: SharedTripStatus.active,
        startedAt: t0,
        lastPointAt: catchUp.lastPointAt,
        lastSyncedAt: catchUp.lastSyncedAt,
      ),
    );
    final seenAt = catchUp.lastSyncedAt;
    expect(view.freshnessAt(seenAt), isNot(TravellerFreshness.current));
    expect(view.isCatchingUpAt(seenAt), isTrue);

    // --- Trip ends: the server is told after the last point ------------------
    await app.repo.endTrip(trip.id, now: DateTime.now().toUtc());
    app.scheduler.requestSync(immediate: true);
    await _until(() async => server.ended.contains(trip.id));
    expect((await app.repo.trip(trip.id))!.shareState, ShareState.stopped);
    await app.close();
  });

  test('stopping sharing while offline is applied when back online, and '
      'points recorded afterwards stay private', () async {
    final app = _App(file, server, network);
    await app.scheduler.start();
    final now = DateTime.now().toUtc();
    final trip = await app.repo.startTrip(
      originLabel: 'Pokhara',
      destinationLabel: 'Jomsom',
      now: now.subtract(const Duration(minutes: 10)),
    );
    await app.sync.startSharing(trip, {'guardian-1'});

    network.online = false;
    server.failWith = const NetworkFailure('offline');
    await app.sync.stopSharing(trip.id);
    for (var i = 0; i < 5; i++) {
      await app.repo.appendPoint(
        TrackPoint(
          id: DriftRecordedTripRepository.newPointId(),
          tripId: trip.id,
          segment: trip.segment,
          recordedAt: now.subtract(Duration(minutes: 5 - i)),
          latitude: 28.2,
          longitude: 83.9,
          accuracyM: 6,
        ),
        distanceDeltaM: 50,
      );
    }
    expect((await app.repo.trip(trip.id))!.shareState, ShareState.stopPending);

    server.failWith = null;
    network.online = true;
    await _until(
      () async =>
          (await app.repo.trip(trip.id))!.shareState == ShareState.stopped,
    );
    expect(server.shares[trip.id], isEmpty);
    expect(server.uploaded, isEmpty);
    await app.close();
  });
}

// On-device test of the offline-to-online workflow with the real Android
// pieces: connectivity_plus (ConnectivityManager), a SQLite file, the Drift
// repository, TripShareSync and SyncScheduler. The server is a fake that
// refuses every call while the device reports no network, so "offline" is the
// phone's real state, switched by tool/run_offline_sync_device_test.sh
// (airplane mode via adb). Retry backoff is set to minutes here, so a quick
// upload after the network returns proves the connectivity event drives it.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/network/connectivity_monitor.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_scheduler.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_status.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/trip_share_sync.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';

import '../test/fakes/fake_family.dart';

void _mark(String step) => debugPrint('YB_IT: $step');

/// Server double that is unreachable whenever the device has no network.
class _NetworkBoundServer extends FakeTripSharingRemote {
  _NetworkBoundServer(this.monitor);
  final ConnectivityMonitor monitor;

  Future<void> _reach() async {
    if (!await monitor.hasNetwork()) {
      throw const NetworkFailure('device offline');
    }
  }

  @override
  Future<void> shareTrip(RecordedTrip trip, Set<String> guardianIds) async {
    await _reach();
    return super.shareTrip(trip, guardianIds);
  }

  @override
  Future<Set<String>> uploadPoints(
    String tripId,
    List<TrackPoint> points,
  ) async {
    await _reach();
    return super.uploadPoints(tripId, points);
  }
}

Future<void> _until(
  String what,
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 90),
}) async {
  final end = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(end)) fail('timed out: $what');
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('points kept while the device is offline are uploaded once, in '
      'order, as soon as Android reports the network back', (tester) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/offline_sync_it.sqlite');
    if (file.existsSync()) file.deleteSync();

    final monitor = PluginConnectivityMonitor();
    expect(await monitor.hasNetwork(), isTrue, reason: 'start online');
    final server = _NetworkBoundServer(monitor);

    var db = AppDatabase(NativeDatabase(file));
    var repo = DriftRecordedTripRepository.forOwner(db, ownerId: 'it-user');
    TripShareSync newSync() => TripShareSync(store: repo, remote: server);
    SyncScheduler newScheduler(TripShareSync sync) => SyncScheduler(
      sync: sync.syncNow,
      connectivity: monitor,
      debounce: const Duration(milliseconds: 200),
      baseRetry: const Duration(minutes: 5),
      maxRetry: const Duration(minutes: 10),
      pollEvery: const Duration(minutes: 30),
    );
    var sync = newSync();
    var scheduler = newScheduler(sync);
    await scheduler.start();

    final t0 = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
      isUtc: true,
    ).subtract(const Duration(minutes: 40));
    var trip = await repo.startTrip(
      originLabel: 'Kathmandu',
      destinationLabel: 'Pokhara',
      now: t0,
    );
    await sync.startSharing(trip, {'guardian'});
    var n = 0;
    Future<TrackPoint> record() async {
      final p = TrackPoint(
        id: DriftRecordedTripRepository.newPointId(),
        tripId: trip.id,
        segment: trip.segment,
        recordedAt: t0.add(Duration(seconds: 15 * n)),
        // Test coordinates only.
        latitude: 27.7 + n * 0.0003,
        longitude: 85.3,
        accuracyM: 8,
      );
      n++;
      expect(await repo.appendPoint(p, distanceDeltaM: 30), isTrue);
      scheduler.requestSync();
      return p;
    }

    final all = <TrackPoint>[];
    for (var i = 0; i < 10; i++) {
      all.add(await record());
    }
    await _until('online upload', () async => server.uploaded.length == 10);

    // --- Host switches airplane mode on ------------------------------------
    _mark('go-offline');
    await _until('Android reports no network', () async {
      return !(await monitor.hasNetwork());
    });
    for (var i = 0; i < 120; i++) {
      all.add(await record()); // 30 minutes of points at 15 s
    }
    await _until(
      'scheduler offline',
      () async => scheduler.status.state == SyncState.offline,
    );
    expect(await repo.pendingPoints(trip.id, limit: 500), hasLength(120));
    _mark('offline-ok pending=120 state=${scheduler.status.state.name}');

    // --- App restart while offline -------------------------------------------
    scheduler.dispose();
    sync.dispose();
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    repo = DriftRecordedTripRepository.forOwner(db, ownerId: 'it-user');
    trip = (await repo.trip(trip.id))!;
    expect(trip.shareState, ShareState.active);
    expect(await repo.pendingPoints(trip.id, limit: 500), hasLength(120));
    sync = newSync();
    scheduler = newScheduler(sync);
    await scheduler.start();
    expect(scheduler.status.state, SyncState.offline);
    _mark('restart-ok');

    // --- Host switches airplane mode off (after a 5 s pause) ----------------
    final back = Stopwatch()..start();
    _mark('go-online');
    await _until('Android reports the network back', monitor.hasNetwork);
    await _until(
      'backlog uploaded',
      () async => (await repo.pendingPoints(trip.id)).isEmpty,
      timeout: const Duration(seconds: 60),
    );
    back.stop();

    expect(server.storedOrder, [for (final p in all) p.id]);
    expect(server.uploaded, hasLength(130));
    expect(scheduler.status.state, SyncState.idle);
    expect((await repo.trip(trip.id))!.lastUploadedAt, isNotNull);
    // The next timed retry was minutes away: only the connectivity event can
    // explain an upload this soon after the host turned the network on.
    expect(back.elapsed, lessThan(const Duration(seconds: 45)));
    expect(scheduler.status.nextAttemptAt, isNull);
    _mark(
      'online-ok uploaded=${server.uploaded.length} '
      'ms_since_go_online=${back.elapsedMilliseconds} (incl. 5 s host delay)',
    );

    scheduler.dispose();
    sync.dispose();
    await db.close();
    file.deleteSync();
  });
}

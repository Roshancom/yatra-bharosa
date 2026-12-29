import 'dart:async';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_scheduler.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_status.dart';

import '../../../fakes/fake_connectivity_monitor.dart';

const _offline = NetworkFailure('SocketException');

/// A sync whose outcome the test decides, recording when it ran.
class _Sync {
  _Sync(this.async);
  final FakeAsync async;
  final runs = <Duration>[];
  final results = <SyncPassResult>[];
  SyncPassResult fallback = const SyncPassResult();
  Completer<void>? gate;
  int running = 0;
  int maxConcurrent = 0;

  Future<SyncPassResult> call() async {
    runs.add(async.elapsed);
    running++;
    maxConcurrent = max(maxConcurrent, running);
    try {
      if (gate != null) await gate!.future;
      return results.isEmpty ? fallback : results.removeAt(0);
    } finally {
      running--;
    }
  }
}

void main() {
  late FakeConnectivityMonitor network;

  setUp(() => network = FakeConnectivityMonitor());

  SyncScheduler scheduler(FakeAsync async, _Sync sync) => SyncScheduler(
    sync: sync.call,
    connectivity: network,
    clock: () => DateTime.utc(2026).add(async.elapsed),
    random: Random(7),
    debounce: const Duration(seconds: 3),
    baseRetry: const Duration(seconds: 5),
    maxRetry: const Duration(minutes: 2),
    pollEvery: const Duration(minutes: 10),
  );

  test('starts with a pass: points kept from before a restart are sent', () {
    fakeAsync((async) {
      final sync = _Sync(async);
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      expect(sync.runs, [Duration.zero]);
      expect(s.status.state, SyncState.idle);
      expect(s.status.lastSuccessAt, isNotNull);
      s.dispose();
    });
  });

  test('failures back off exponentially with jitter, capped', () {
    fakeAsync((async) {
      final sync = _Sync(async)
        ..fallback = const SyncPassResult(failure: _offline);
      final s = scheduler(async, sync)..start();
      async.elapse(const Duration(minutes: 12));

      final gaps = [
        for (var i = 1; i < sync.runs.length; i++)
          sync.runs[i] - sync.runs[i - 1],
      ];
      // 5, 10, 20, 40, 80 s then capped at 120 s, each ±20 %.
      const expected = [5, 10, 20, 40, 80, 120, 120];
      for (var i = 0; i < expected.length; i++) {
        final secs = gaps[i].inMilliseconds / 1000;
        expect(
          secs,
          inInclusiveRange(expected[i] * 0.8, min(expected[i] * 1.2, 120)),
          reason: 'retry ${i + 1}',
        );
      }
      expect(s.status.state, SyncState.offline);
      expect(s.status.lastFailure, isA<NetworkFailure>());
      expect(s.status.consecutiveFailures, sync.runs.length);
      expect(s.status.nextAttemptAt, isNotNull);
      s.dispose();
    });
  });

  test('connection restored: sends at once and resets the backoff', () {
    fakeAsync((async) {
      final sync = _Sync(async)
        ..fallback = const SyncPassResult(failure: _offline);
      final s = scheduler(async, sync)..start();
      async.elapse(const Duration(minutes: 3)); // several failures
      network.online = false;
      async.flushMicrotasks();
      expect(s.status.networkAvailable, isFalse);
      final before = sync.runs.length;

      // While no network at all, retries slow down to the cap.
      async.elapse(const Duration(seconds: 100));
      expect(sync.runs.length, before);

      sync.fallback = const SyncPassResult();
      network.online = true;
      async.flushMicrotasks();
      expect(sync.runs.length, before + 1);
      expect(sync.runs.last, const Duration(minutes: 4, seconds: 40));
      expect(s.status.state, SyncState.idle);
      expect(s.status.consecutiveFailures, 0);
      expect(s.status.nextAttemptAt, isNull);
      s.dispose();
    });
  });

  test('server errors are retried too, as "retrying"', () {
    fakeAsync((async) {
      final sync = _Sync(async)
        ..results.add(
          const SyncPassResult(failure: SessionExpiredFailure('JWT expired')),
        );
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      expect(s.status.state, SyncState.retrying);
      async.elapse(const Duration(seconds: 7));
      expect(sync.runs, hasLength(2));
      expect(s.status.state, SyncState.idle);
      s.dispose();
    });
  });

  test('a burst of new points is one pass after the debounce', () {
    fakeAsync((async) {
      final sync = _Sync(async);
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      for (var i = 0; i < 5; i++) {
        s.requestSync();
        async.elapse(const Duration(milliseconds: 500));
      }
      expect(sync.runs, hasLength(1));
      async.elapse(const Duration(seconds: 3));
      expect(sync.runs, hasLength(2));
      s.dispose();
    });
  });

  test('"Retry now" skips the backoff wait', () {
    fakeAsync((async) {
      final sync = _Sync(async)
        ..results.add(const SyncPassResult(failure: _offline));
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      expect(s.status.nextAttemptAt, isNotNull);
      s.requestSync(immediate: true);
      async.flushMicrotasks();
      expect(sync.runs, hasLength(2));
      expect(s.status.state, SyncState.idle);
      // The cancelled retry does not fire later.
      async.elapse(const Duration(minutes: 1));
      expect(sync.runs, hasLength(2));
      s.dispose();
    });
  });

  test('work left over (large backlog) runs again right away', () {
    fakeAsync((async) {
      final sync = _Sync(async)
        ..results.addAll([
          const SyncPassResult(moreWork: true),
          const SyncPassResult(moreWork: true),
        ]);
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      expect(sync.runs, hasLength(3));
      s.dispose();
    });
  });

  test('never runs two passes at once; requests meanwhile add one pass', () {
    fakeAsync((async) {
      final sync = _Sync(async)..gate = Completer<void>();
      final s = scheduler(async, sync)..start();
      async.flushMicrotasks();
      s.requestSync(immediate: true);
      s.requestSync(immediate: true);
      network.online = false;
      network.online = true;
      async.flushMicrotasks();
      expect(sync.runs, hasLength(1));
      sync.gate!.complete();
      sync.gate = null;
      async.flushMicrotasks();
      expect(sync.runs, hasLength(2));
      expect(sync.maxConcurrent, 1);
      s.dispose();
    });
  });

  test('a thrown failure is handled like a failed pass', () {
    fakeAsync((async) {
      var calls = 0;
      final s = SyncScheduler(
        sync: () async {
          calls++;
          throw const LocalStorageFailure('disk');
        },
        connectivity: network,
        random: Random(1),
      )..start();
      async.flushMicrotasks();
      expect(s.status.state, SyncState.retrying);
      expect(s.status.lastFailure, isA<LocalStorageFailure>());
      s.dispose();
      async.elapse(const Duration(minutes: 5));
      expect(calls, 1, reason: 'nothing runs after dispose');
    });
  });

  test('the safety poll runs when nothing else triggered a pass', () {
    fakeAsync((async) {
      final sync = _Sync(async);
      final s = scheduler(async, sync)..start();
      async.elapse(const Duration(minutes: 21));
      expect(sync.runs, hasLength(3));
      s.dispose();
    });
  });
}

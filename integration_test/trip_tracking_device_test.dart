// On-device test of GPS trip recording with the real stack: geolocator, the
// Android foreground service (its own isolate), and the SQLite file database.
// Only sign-in is faked (no Supabase in the test build).
//
// Run with tool/run_trip_device_test.sh, which grants location permission and
// feeds simulated GPS positions to the emulator (`adb emu geo fix`) while the
// test runs, presses Home for the background phase, and reopens the app.
//
// On a physical phone, run the same command and walk or drive instead of the
// simulated feed (allow location when asked).

import 'package:flutter/scheduler.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/app/app.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/database/database_providers.dart';
import 'package:yatra_bharosa/features/auth/auth_di.dart';
import 'package:yatra_bharosa/features/places/places_di.dart';
import 'package:yatra_bharosa/features/settings/settings_di.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/trips_di.dart';

import '../test/fakes/fake_auth_repository.dart';
import '../test/fakes/fake_places.dart';
import '../test/fakes/fake_profile_repository.dart';
import '../test/fakes/in_memory_settings_repository.dart';

/// Marker lines the host script waits for in logcat.
void _mark(String step) => debugPrint('YB_IT: $step');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('records real GPS in the foreground service, also in the '
      'background; pause, resume and end', (tester) async {
    FlutterForegroundTask.initCommunicationPort();
    final db = AppDatabase.open();
    addTearDown(db.close);
    final device = DriftRecordedTripRepository.device(db);
    // Start from a clean phone state (earlier runs).
    await db.delete(db.localTrips).go();

    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final user = auth.seedSignedIn(email: 'device-test@example.com');
    profiles.seed(FakeProfileRepository.sample(user.id));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvProvider.overrideWithValue(
            AppEnv.parse(const {'APP_ENV': 'dev', 'USE_DEMO_DATA': 'true'}),
          ),
          appDatabaseProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(profiles),
          placeSearchRepositoryProvider.overrideWithValue(
            FakePlaceSearchRepository(),
          ),
          routeRepositoryProvider.overrideWithValue(FakeRouteRepository()),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(),
          ),
        ],
        child: const YatraBharosaApp(),
      ),
    );

    /// Pumps frames for real time until [done] holds.
    Future<void> waitFor(
      String what,
      Future<bool> Function() done, {
      Duration timeout = const Duration(seconds: 90),
    }) async {
      final deadline = DateTime.now().add(timeout);
      while (!await done()) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Timed out waiting for $what');
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
        await tester.pump();
      }
    }

    /// The trip under test, read straight from the database the service
    /// writes to.
    Future<RecordedTrip> trip() async =>
        await device.currentTrip() ??
        (await device.watchCompletedTrips().first).first;

    Future<void> tap(String text) async {
      final finder = find.text(text);
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 300));
    }

    await waitFor(
      'start screen',
      () async => find.text('Where to?').evaluate().isNotEmpty,
    );
    for (final (field, name) in const [
      ('FROM', 'Kathmandu'),
      ('DESTINATION', 'Pokhara'),
    ]) {
      await tap(field);
      await waitFor(
        'place picker',
        () async => find.byKey(const Key('place-search')).evaluate().isNotEmpty,
      );
      await tester.enterText(find.byKey(const Key('place-search')), name);
      final suggestion = find.widgetWithText(ListTile, name);
      await waitFor(
        'place suggestion',
        () async => suggestion.evaluate().isNotEmpty,
      );
      await tester.tap(suggestion);
      await tester.pump(const Duration(milliseconds: 300));
      await tap('Confirm');
      await waitFor(
        'start screen after picking',
        () async => find.byKey(const Key('place-search')).evaluate().isEmpty,
      );
    }
    await tap('Start travel');
    await waitFor(
      'live screen',
      () async => find.text('To Pokhara').evaluate().isNotEmpty,
    );
    expect(await FlutterForegroundTask.isRunningService, isTrue);
    _mark('started');

    // Foreground recording from real GPS fixes.
    await waitFor('3 GPS points', () async => (await trip()).pointCount >= 3);
    final foreground = await trip();
    expect(foreground.distanceMeters, greaterThan(0));
    await waitFor(
      'points on screen',
      () async => find
          .textContaining('Waiting for the first GPS fix')
          .evaluate()
          .isEmpty,
    );
    _mark(
      'foreground ok: ${foreground.pointCount} points, '
      '${foreground.distanceMeters.toStringAsFixed(1)} m',
    );

    // Background: the host presses Home now and reopens the app after ~25 s.
    _mark('background-now');
    final before = (await trip()).pointCount;
    await Future<void>.delayed(const Duration(seconds: 20));
    final during = (await trip()).pointCount;
    expect(
      during,
      greaterThan(before),
      reason: 'points recorded while in background',
    );
    _mark('background ok: $before -> $during points');
    await waitFor(
      'app back in foreground',
      () async =>
          SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
    await tester.pump(const Duration(seconds: 1));

    // Pause (as from the notification) with another screen open: the service
    // stops and no points are added.
    await tap('Home');
    await waitFor(
      'start screen again',
      () async => find.text('Open').evaluate().isNotEmpty,
    );
    await ProviderScope.containerOf(tester.element(find.text('Open')))
        .read(tripTrackingCoordinatorProvider)
        .pause((await trip()).id);
    await waitFor(
      'paused',
      () async => (await trip()).phase == TripPhase.paused,
    );
    await waitFor(
      'service stopped',
      () async => !await FlutterForegroundTask.isRunningService,
    );
    final pausedCount = (await trip()).pointCount;
    await Future<void>.delayed(const Duration(seconds: 8));
    expect(
      (await trip()).pointCount,
      pausedCount,
      reason: 'nothing recorded while paused',
    );
    _mark('pause ok');

    // Opening the live trip resumes it: a new segment, recording again.
    await tap('Open');
    await waitFor(
      'service running',
      () async => await FlutterForegroundTask.isRunningService,
    );
    await waitFor(
      'points after resume',
      () async => (await trip()).pointCount >= pausedCount + 2,
    );
    final points = await device.watchPoints((await trip()).id).first;
    expect(points.last.segment, 1);
    for (var i = 1; i < points.length; i++) {
      expect(
        points[i].recordedAt.isAfter(points[i - 1].recordedAt),
        isTrue,
        reason: 'chronological order',
      );
    }
    _mark('resume ok: ${points.length} points');

    // End: service stops; the trip detail shows the result.
    await tap('End trip');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(TextButton, 'End trip'));
    await waitFor(
      'completed',
      () async => (await device.currentTrip()) == null,
    );
    await waitFor(
      'detail screen',
      () async =>
          find.text('Completed').evaluate().isNotEmpty ||
          find.text('Incomplete').evaluate().isNotEmpty,
    );
    expect(await FlutterForegroundTask.isRunningService, isFalse);
    final done = (await device.watchCompletedTrips().first).first;
    expect(done.endedAt, isNotNull);
    expect(done.endedAt!.isAfter(done.startedAt), isTrue);
    _mark(
      'end ok: ${done.pointCount} points, '
      '${done.distanceMeters.toStringAsFixed(1)} m, '
      'moving ${done.movingDuration(DateTime.now().toUtc()).inSeconds} s',
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/location_fix.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';
import 'package:yatra_bharosa/features/trips/domain/services/tracking_service.dart';

import '../helpers/test_app.dart';

/// Test coordinates only; production code never hardcodes positions.
TrackPoint _point(
  RecordedTrip trip,
  int index, {
  required double metresNorth,
  int? segment,
}) => TrackPoint(
  id: '${trip.id}-p$index',
  tripId: trip.id,
  segment: segment ?? trip.segment,
  recordedAt: testNow.subtract(Duration(seconds: 20 - index * 10)),
  latitude: 27.7 + metresNorth / 111195,
  longitude: 85.3,
  accuracyM: 7,
  speedMps: 12.5,
);

RecordedTrip _trip({
  String id = 'seeded',
  TripPhase phase = TripPhase.recording,
  PauseReason? reason,
  DateTime? endedAt,
}) => RecordedTrip(
  id: id,
  originLabel: 'Kathmandu',
  destinationLabel: 'Pokhara',
  phase: phase,
  startedAt: testNow.subtract(const Duration(hours: 1)),
  pausedAt: phase == TripPhase.paused ? testNow : null,
  pauseReason: reason,
  endedAt: endedAt,
);

Future<void> _openSignedIn(WidgetTester tester, TripFakes trips) async {
  usePhoneViewport(tester);
  final fakes = signedInFakes();
  await pumpApp(
    tester,
    buildTestApp(auth: fakes.auth, profiles: fakes.profiles, trips: trips),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _startToPokhara(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('map-pin-Pokhara')));
  await tester.pumpAndSettle();
  await _tapVisible(tester, find.text('Start travel'));
}

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('Start screen shows the real current GPS position', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.location.fix = LocationFix(
      latitude: 27.71234,
      longitude: 85.31234,
      accuracyM: 9.4,
      recordedAt: testNow,
    );
    await _openSignedIn(tester, trips);
    expect(find.text('YOUR LOCATION'), findsOneWidget);
    expect(find.textContaining('27.71234, 85.31234 · ±9 m'), findsOneWidget);
  });

  testWidgets('Denied location permission blocks the start and explains it', (
    tester,
  ) async {
    final trips = TripFakes(locationProblem: LocationAccessProblem.denied);
    await _openSignedIn(tester, trips);
    // The location card already explains the problem without prompting.
    expect(trips.location.requestCount, 0);

    await _startToPokhara(tester);
    expect(trips.location.requestCount, 1);
    expect(trips.repository.all, isEmpty);
    expect(trips.tracker.started, isEmpty);
    expect(find.text('Where to?'), findsOneWidget);
    expect(
      find.text('Allow location access so Yatra Bharosa can record your trip.'),
      findsWidgets,
    );

    // The user allows it in the prompt; starting now works.
    trips.location.onRequest = () => null;
    await _tapVisible(tester, find.text('Start travel'));
    expect(find.text('To Pokhara'), findsOneWidget);
    expect(trips.tracker.started.single.destinationLabel, 'Pokhara');
  });

  testWidgets('Permanently blocked location sends the user to settings', (
    tester,
  ) async {
    final trips = TripFakes(
      locationProblem: LocationAccessProblem.deniedForever,
    );
    await _openSignedIn(tester, trips);
    await _startToPokhara(tester);
    await _tapVisible(tester, find.text('Settings').last);
    expect(trips.location.openedSettings, [
      LocationAccessProblem.deniedForever,
    ]);
  });

  testWidgets(
    'Live trip shows points recorded by the tracker; pause and resume',
    (tester) async {
      final trips = TripFakes();
      await _openSignedIn(tester, trips);
      await _startToPokhara(tester);
      expect(
        find.textContaining('Waiting for the first GPS fix'),
        findsOneWidget,
      );

      // The background tracker stores points and signals the app.
      final trip = trips.repository.all.single;
      await trips.repository.appendPoint(
        _point(trip, 0, metresNorth: 0),
        distanceDeltaM: 0,
      );
      await trips.repository.appendPoint(
        _point(trip, 1, metresNorth: 1200),
        distanceDeltaM: 1200,
      );
      trips.tracker.emit(TrackingSignal.pointRecorded);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Waiting for the first GPS fix'),
        findsNothing,
      );
      expect(find.text('1.2 km'), findsOneWidget);
      expect(find.text('45'), findsOneWidget, reason: '12.5 m/s on the gauge');
      expect(find.textContaining('±7 m'), findsOneWidget);
      expect(find.text('2 on this phone'), findsOneWidget);
      expect(trips.repository.notifyCount, greaterThan(0));

      await _tapVisible(tester, find.text('Pause recording'));
      expect(find.text('Paused'), findsOneWidget);
      expect(trips.tracker.running, isFalse);

      await _tapVisible(tester, find.text('Resume recording'));
      expect(find.text('Recording'), findsOneWidget);
      expect(trips.tracker.started.last.segment, 1);
    },
  );

  testWidgets('Location switched off during recording shows a warning', (
    tester,
  ) async {
    final trips = TripFakes();
    await _openSignedIn(tester, trips);
    await _startToPokhara(tester);
    trips.tracker.emit(TrackingSignal.locationOff);
    await tester.pumpAndSettle();
    expect(
      find.text('Location is off. Turn it on to keep recording.'),
      findsOneWidget,
    );
    await _tapVisible(tester, find.text('Turn on'));
    expect(trips.location.openedSettings, [
      LocationAccessProblem.serviceDisabled,
    ]);

    trips.tracker.emit(TrackingSignal.locationOn);
    await tester.pumpAndSettle();
    expect(
      find.text('Location is off. Turn it on to keep recording.'),
      findsNothing,
    );
  });

  testWidgets('Opening the app resumes a recording interrupted by a restart', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.repository.seed(_trip());
    // Tracker not running: the phone restarted or the app was killed.
    await _openSignedIn(tester, trips);
    expect(trips.tracker.started.single.segment, 1, reason: 'new segment');
    await _tapVisible(tester, find.text('Open'));
    expect(find.text('To Pokhara'), findsOneWidget);
    expect(find.text('Recording'), findsOneWidget);
  });

  testWidgets('Revoked permission pauses the trip and says why', (
    tester,
  ) async {
    final trips = TripFakes(locationProblem: LocationAccessProblem.denied);
    trips.repository.seed(_trip());
    await _openSignedIn(tester, trips);
    expect(trips.tracker.started, isEmpty);
    expect(
      trips.repository.all.single.pauseReason,
      PauseReason.permissionRevoked,
    );

    await _tapVisible(tester, find.text('Open'));
    expect(find.text('Paused'), findsOneWidget);
    expect(
      find.textContaining('location permission was turned off'),
      findsOneWidget,
    );

    // Resuming asks again; still denied keeps it paused.
    await _tapVisible(tester, find.text('Resume recording'));
    expect(find.text('Paused'), findsOneWidget);
    expect(trips.tracker.started, isEmpty);
  });

  testWidgets('My trips lists completed trips and opens the route detail', (
    tester,
  ) async {
    final trips = TripFakes();
    final trip = trips.repository.seed(_trip(id: 'done'));
    for (var i = 0; i < 3; i++) {
      await trips.repository.appendPoint(
        _point(trip, i, metresNorth: i * 500.0),
        distanceDeltaM: i == 0 ? 0 : 500,
      );
    }
    await trips.repository.endTrip(trip.id, now: testNow);
    await _openSignedIn(tester, trips);

    await tester.tap(find.text('My trips'));
    await tester.pumpAndSettle();
    expect(find.text('Kathmandu to Pokhara'), findsOneWidget);
    expect(find.textContaining('1.0 km · 1 h 00 min'), findsOneWidget);

    await tester.tap(find.text('Kathmandu to Pokhara'));
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('1.0 km'), findsOneWidget);
    expect(find.text('GPS points'), findsOneWidget);
    expect(find.byTooltip('Back to My trips'), findsOneWidget);
  });

  testWidgets('My trips without any trip shows an empty state', (tester) async {
    await _openSignedIn(tester, TripFakes());
    await tester.tap(find.text('My trips'));
    await tester.pumpAndSettle();
    expect(find.text('No trips yet'), findsOneWidget);
  });

  testWidgets('Signing out stops recording and keeps the trip', (tester) async {
    final trips = TripFakes();
    await _openSignedIn(tester, trips);
    await _startToPokhara(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Sign out'));

    expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
    expect(trips.tracker.running, isFalse);
    expect(trips.repository.all.single.phase, TripPhase.completed);
  });
}

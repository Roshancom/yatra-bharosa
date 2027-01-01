import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/error/error_reporter.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/planned_route.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/presentation/widgets/recorded_trip_widgets.dart';

import '../fakes/fake_family.dart';
import '../helpers/test_app.dart';

class _Reports implements ErrorReporter {
  final errors = <Object>[];

  @override
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  }) => errors.add(error);
}

final _start = find.text('Start travel');

/// Start travel with the route Kathmandu to Pokhara on screen.
Future<_Reports> _plan(WidgetTester tester, TripFakes trips) async {
  usePhoneViewport(tester);
  final fakes = signedInFakes();
  final reports = _Reports();
  trips.family.members_.add(FakeFamilyRepository.guardian('aama-id', 'Aama'));
  await pumpApp(
    tester,
    buildTestApp(
      auth: fakes.auth,
      profiles: fakes.profiles,
      trips: trips,
      overrides: [errorReporterProvider.overrideWithValue(reports)],
    ),
  );
  await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
  await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
  return reports;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

const _planned = PlannedRoute(
  origin: GeoPoint(27.71, 85.32),
  destination: GeoPoint(28.21, 83.99),
  distanceMeters: 199400,
  duration: Duration(hours: 5, minutes: 5),
);

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('without sharing: saves the whole plan and opens the trip', (
    tester,
  ) async {
    final trips = TripFakes();
    final reports = await _plan(tester, trips);
    await _tap(tester, _start);

    final trip = trips.repository.all.single;
    expect(trip.title, 'Kathmandu to Pokhara');
    expect(trip.planned, _planned);
    expect(trip.shareWith, isEmpty);
    expect(trips.sharing.calls, isEmpty);
    expect(find.text('To Pokhara'), findsOneWidget);
    expect(find.text('199 km · 5 h 05 min'), findsOneWidget);
    expect(reports.errors, isEmpty);
  });

  testWidgets('with sharing on a slow connection: the trip opens at once and '
      'success is not reported as a failure', (tester) async {
    final trips = TripFakes();
    final gate = trips.sharing.shareGate = Completer<void>();
    final reports = await _plan(tester, trips);
    await _tap(tester, find.text('Aama'));
    await _tap(tester, _start);
    expect(find.text('To Pokhara'), findsOneWidget);
    expect(trips.repository.all.single.shareWith, {'aama-id'});

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Trip shared with 1.'), findsOneWidget);
    expect(find.textContaining('sharing failed'), findsNothing);
    expect(trips.repository.all.single.shareState, ShareState.active);
    expect(trips.repository.all.single.planned, _planned);
    expect(reports.errors, isEmpty);
  });

  for (final (failure, text) in const [
    (NetworkFailure(), 'No internet connection.'),
    (SessionExpiredFailure(), 'Please sign in again.'),
    (PermissionDeniedFailure(), 'You do not have access'),
  ]) {
    testWidgets('sharing fails (${failure.runtimeType}): the trip still runs, '
        'the reason is shown and logged, and sharing can be repeated', (
      tester,
    ) async {
      final trips = TripFakes()..sharing.failWith = failure;
      final reports = await _plan(tester, trips);
      await _tap(tester, find.text('Aama'));
      await _tap(tester, _start);
      expect(trips.repository.all.single.phase, TripPhase.recording);
      expect(trips.tracker.running, isTrue);
      expect(find.text('To Pokhara'), findsOneWidget);
      expect(find.textContaining('sharing failed: '), findsOneWidget);
      expect(find.textContaining(text), findsOneWidget);
      expect(reports.errors, contains(failure));

      // The same person is already chosen when trying again.
      trips.sharing.failWith = null;
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Share with family'));
      await tester.tap(find.text('Share with 1'));
      await tester.pumpAndSettle();
      expect(trips.repository.all.single.shareState, ShareState.active);
    });
  }

  testWidgets('a double tap starts one trip and shows the loading state', (
    tester,
  ) async {
    final trips = TripFakes();
    final gate = trips.tracker.gate = Completer<void>();
    await _plan(tester, trips);
    await tester.ensureVisible(_start);
    await tester.pumpAndSettle();
    await tester.tap(_start);
    await tester.tap(_start);
    await tester.pump();
    final button = find.widgetWithText(ElevatedButton, 'Starting…');
    expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
    await tester.tap(button);
    gate.complete();
    await tester.pumpAndSettle();
    expect(trips.repository.all, hasLength(1));
    expect(trips.tracker.started, hasLength(1));
    expect(trips.location.requestCount, 1);
  });

  testWidgets('a platform error names the problem and is logged', (
    tester,
  ) async {
    final trips = TripFakes();
    // What the browser did before this was fixed.
    trips.location.onRequest = () =>
        throw UnimplementedError('getLocationAccuracy()');
    final reports = await _plan(tester, trips);
    await _tap(tester, _start);
    expect(
      find.text('Location recording could not be started. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('Something went wrong'), findsNothing);
    final logged = reports.errors.whereType<TrackingFailure>().single;
    expect(logged.cause, isA<UnimplementedError>());
    expect(trips.repository.all, isEmpty);
  });

  testWidgets('blocked location in a browser says how to allow it', (
    tester,
  ) async {
    final trips = TripFakes(
      locationProblem: LocationAccessProblem.deniedForever,
    );
    trips.location.canOpenSettings = false;
    await _plan(tester, trips);
    await _tap(tester, _start);
    expect(find.text(browserLocationBlockedMessage), findsOneWidget);
    trips.location.onRequest = () => null;
    await _tap(tester, find.text('Try again'));
    await _tap(tester, _start);
    expect(find.text('To Pokhara'), findsOneWidget);
  });

  testWidgets('the live trip has no pause button and no text about keeping '
      'the browser tab open', (tester) async {
    final trips = TripFakes();
    trips.tracker.recordsInBackground = false;
    await _plan(tester, trips);
    await _tap(tester, _start);
    expect(find.text('End trip'), findsOneWidget);
    expect(find.text('Pause recording'), findsNothing);
    expect(find.textContaining('browser tab'), findsNothing);
    expect(find.textContaining('app closed'), findsNothing);
    expect(trips.tracker.running, isTrue);
  });
}

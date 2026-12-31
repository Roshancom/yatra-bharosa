import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/location_fix.dart';

import '../helpers/test_app.dart';

Future<TripFakes> _open(WidgetTester tester, {TripFakes? trips}) async {
  usePhoneViewport(tester);
  final t = trips ?? TripFakes();
  final fakes = signedInFakes();
  await pumpApp(
    tester,
    buildTestApp(auth: fakes.auth, profiles: fakes.profiles, trips: t),
  );
  return t;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final _map = find.byType(FlutterMap);
final _search = find.byKey(const Key('place-search'));

ElevatedButton _button(WidgetTester tester, String label) =>
    tester.widget(find.widgetWithText(ElevatedButton, label));

/// Lets a map tap through (it first waits for a possible double tap) and the
/// address lookup finish.
Future<void> _tapMap(WidgetTester tester, Offset offsetFromCentre) async {
  await tester.tapAt(tester.getCenter(_map) + offsetFromCentre);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('no map until both places are chosen; then the route with '
      'distance and time', (tester) async {
    final trips = await _open(tester);
    expect(find.text('Set From'), findsNothing);
    expect(find.text('Set Destination'), findsNothing);
    expect(_map, findsNothing);

    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    expect(find.text('Pokhara'), findsOneWidget);
    // From is still only the profile's city name, without a position.
    expect(_map, findsNothing);
    expect(
      find.text('Choose "Kathmandu" on the map before you start.'),
      findsOneWidget,
    );

    // The picker already searches for that name.
    await _tap(tester, find.text('Choose'));
    await tester.tap(find.widgetWithText(ListTile, 'Kathmandu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(_map, findsOneWidget);
    expect(find.byKey(const Key('route-from-marker')), findsOneWidget);
    expect(find.byKey(const Key('route-to-marker')), findsOneWidget);
    expect(find.text('199 km'), findsOneWidget);
    expect(find.text('5 h 05 min'), findsOneWidget);
    // The whole route is on screen.
    final bounds = tester
        .widget<PolylineLayer>(find.byType(PolylineLayer))
        .polylines
        .single
        .boundingBox;
    final camera = MapCamera.of(tester.element(find.byType(PolylineLayer)));
    expect(camera.visibleBounds.containsBounds(bounds), isTrue);

    // Changing one end asks for a new route.
    await pickPlace(tester, field: 'DESTINATION', name: 'Butwal');
    expect(trips.routes.requests, hasLength(2));
    expect(trips.routes.requests.last.$2.longitude, 83.45);
    final moved = MapCamera.of(tester.element(find.byType(PolylineLayer)));
    expect(
      moved.visibleBounds.containsBounds(
        tester
            .widget<PolylineLayer>(find.byType(PolylineLayer))
            .polylines
            .single
            .boundingBox,
      ),
      isTrue,
    );
  });

  testWidgets('one finger on the route map scrolls the page', (tester) async {
    await _open(tester);
    await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    final before = tester.getTopLeft(_map).dy;
    await tester.drag(_map, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_map).dy, lessThan(before - 50));
  });

  testWidgets('tapping or dragging the map picks the point under the pin', (
    tester,
  ) async {
    final trips = await _open(tester);
    await _tap(tester, find.text('DESTINATION'));
    expect(_button(tester, 'Confirm').onPressed, isNull);

    await _tapMap(tester, const Offset(60, 40));
    expect(find.text('Prithvi Highway'), findsOneWidget);
    expect(find.text('Dhading, Nepal'), findsOneWidget);
    expect(_button(tester, 'Confirm').onPressed, isNotNull);
    final tapped = trips.places.lookups.single;
    final center = MapCamera.of(
      tester.element(find.byType(SimpleAttributionLayer)),
    ).center;
    expect(center.latitude, closeTo(tapped.latitude, 1e-6));
    expect(center.longitude, closeTo(tapped.longitude, 1e-6));

    trips.places.reverseName = 'Mugling';
    await tester.drag(_map, const Offset(-80, 0));
    await tester.pump();
    expect(find.text('Finding the address…'), findsOneWidget);
    expect(_button(tester, 'Confirm').onPressed, isNull);
    await tester.pumpAndSettle();
    expect(find.text('Mugling'), findsOneWidget);
    expect(trips.places.lookups, hasLength(2), reason: 'one per drag');
    expect(trips.places.lookups.last.longitude, greaterThan(tapped.longitude));

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('Mugling'), findsOneWidget);
  });

  testWidgets('"Use my current location" fills in the GPS position', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.location.fix = LocationFix(
      latitude: 27.9,
      longitude: 84.9,
      accuracyM: 8,
      recordedAt: testNow,
    );
    await _open(tester, trips: trips);
    await _tap(tester, find.text('FROM'));
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(trips.places.lookups.single.latitude, 27.9);
    expect(find.text('Prithvi Highway'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Prithvi Highway'), findsOneWidget);
  });

  testWidgets('denied location is explained; the map still works', (
    tester,
  ) async {
    final trips = TripFakes(locationProblem: LocationAccessProblem.denied);
    await _open(tester, trips: trips);
    await _tap(tester, find.text('DESTINATION'));
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Location access was not allowed. You can still search or tap the '
        'map.',
      ),
      findsOneWidget,
    );
    await _tapMap(tester, const Offset(0, 50));
    expect(find.textContaining('was not allowed'), findsNothing);
    expect(_button(tester, 'Confirm').onPressed, isNotNull);
  });

  testWidgets('the picker fits small and landscape phones, also with the '
      'keyboard open', (tester) async {
    final trips = TripFakes(
      locationProblem: LocationAccessProblem.deniedForever,
    );
    await _open(tester, trips: trips);
    await _tap(tester, find.text('DESTINATION'));
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    addTearDown(tester.view.resetViewInsets);
    // Any overflow fails the test.
    for (final (size, keyboard) in const [
      (Size(320, 568), 0.0),
      (Size(320, 568), 260.0),
      (Size(640, 360), 0.0),
      (Size(640, 360), 200.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(
        find.text('Confirm'),
        keyboard == 0 ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('no GPS position in time is explained', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('DESTINATION'));
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your position could not be found'),
      findsOneWidget,
    );
  });

  testWidgets('search waits for a pause, and says when nothing matches', (
    tester,
  ) async {
    final trips = await _open(tester);
    await _tap(tester, find.text('DESTINATION'));
    await tester.enterText(_search, 'Pok');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.enterText(_search, 'Pokha');
    await tester.pumpAndSettle();
    expect(trips.places.searches, ['Pokha']);
    expect(find.widgetWithText(ListTile, 'Pokhara'), findsOneWidget);

    await tester.enterText(_search, 'Zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No places found for "Zzz"'), findsOneWidget);
  });

  testWidgets(
    'offline: search says so; From needs the map, the destination may '
    'be a name',
    (tester) async {
      final trips = TripFakes();
      trips.places.failWith = const NetworkFailure();
      await _open(tester, trips: trips);
      await _tap(tester, find.text('DESTINATION'));

      // The map still gives a position without an address.
      await _tapMap(tester, const Offset(0, 50));
      expect(find.textContaining('Pinned location ('), findsOneWidget);
      expect(find.textContaining('address could not be'), findsOneWidget);

      await tester.enterText(_search, 'Pokhara');
      await tester.pumpAndSettle();
      expect(find.textContaining('Search is not available'), findsOneWidget);
      await tester.tap(find.text('Use "Pokhara"'));
      await tester.pumpAndSettle();
      expect(_map, findsNothing);
      expect(_button(tester, 'Start travel').onPressed, isNull);

      // From: no "use the name" shortcut, but the map works offline.
      await _tap(tester, find.text('Choose'));
      await tester.enterText(_search, 'Kathmandu');
      await tester.pumpAndSettle();
      expect(find.text('Use "Kathmandu"'), findsNothing);
      expect(find.textContaining('tap your starting place'), findsOneWidget);
      await tester.enterText(_search, '');
      await tester.pumpAndSettle();
      await _tapMap(tester, const Offset(0, 50));
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Start travel'));
      expect(find.text('To Pokhara'), findsOneWidget);
      expect(trips.repository.all.single.planned.origin, isNotNull);
    },
  );

  testWidgets('the same place cannot be both ends', (tester) async {
    await _open(tester);
    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    await _tap(tester, find.text('FROM'));
    await tester.enterText(_search, 'Pokhara');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Pokhara'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'From and Destination are the same place. Choose a different one.',
      ),
      findsOneWidget,
    );
    expect(_button(tester, 'Confirm').onPressed, isNull);
  });

  testWidgets('route: spinner, then no route, then an error with retry', (
    tester,
  ) async {
    final trips = await _open(tester);
    final gate = trips.routes.gate = Completer<void>();
    trips.routes.noRoute = true;
    await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
    await pickPlace(
      tester,
      field: 'DESTINATION',
      name: 'Pokhara',
      settle: false,
    );
    expect(find.text('Finding the road route…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('No road route found'), findsOneWidget);

    trips.routes
      ..noRoute = false
      ..failWith = const NetworkFailure();
    await pickPlace(tester, field: 'DESTINATION', name: 'Butwal');
    expect(find.textContaining('Could not load the route'), findsOneWidget);
    trips.routes.failWith = null;
    await _tap(tester, find.text('Retry'));
    expect(find.text('199 km'), findsOneWidget);
  });
}

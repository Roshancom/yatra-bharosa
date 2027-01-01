import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/widgets/app_card.dart';
import 'package:yatra_bharosa/core/widgets/person_tile.dart';
import 'package:yatra_bharosa/features/family/domain/entities/shared_trip.dart';
import 'package:yatra_bharosa/features/family/presentation/controllers/shared_trip_controllers.dart';

import '../fakes/fake_family.dart';
import '../helpers/test_app.dart';

// Test coordinates only.
SharedTrip _trip(
  String id, {
  SharedTripStatus status = SharedTripStatus.active,
  String to = 'Pokhara',
  Duration ago = const Duration(hours: 1),
}) => SharedTrip(
  id: id,
  travellerId: 'sita-id',
  originLabel: 'Kathmandu',
  destinationLabel: to,
  status: status,
  startedAt: testNow.subtract(ago),
  endedAt: status == SharedTripStatus.active
      ? null
      : testNow.subtract(ago - const Duration(minutes: 30)),
  origin: const GeoPoint(27.71, 85.32),
  destination: const GeoPoint(28.21, 83.99),
  lastLat: 27.70001,
  lastLng: 85.30002,
  lastPointAt: testNow.subtract(const Duration(seconds: 40)),
  lastSyncedAt: testNow.subtract(const Duration(seconds: 30)),
  pointCount: 2,
);

void _share(TripFakes trips, SharedTrip trip) {
  trips.shared
    ..trips[trip.id] = trip
    ..grants[trip.id] = TripShareGrant(
      tripId: trip.id,
      sharedAt: trip.startedAt,
    )
    ..points[trip.id] = [
      for (var i = 0; i < 2; i++)
        SharedPoint(
          id: '${trip.id}-$i',
          recordedAt: trip.startedAt.add(Duration(minutes: i)),
          lat: 27.7 + i / 100,
          lng: 85.3,
        ),
    ];
}

/// Signed in as a guardian of Sita, on the Abhibhavak tab.
Future<void> _open(
  WidgetTester tester,
  TripFakes trips, {
  bool settle = true,
  bool follow = true,
}) async {
  usePhoneViewport(tester);
  if (follow && trips.family.members_.isEmpty) {
    trips.family.members_.add(
      FakeFamilyRepository.traveller('sita-id', 'Sita'),
    );
  }
  final fakes = signedInFakes(email: 'guardian@example.com');
  await pumpApp(
    tester,
    buildTestApp(auth: fakes.auth, profiles: fakes.profiles, trips: trips),
  );
  await tester.tap(find.text('Abhibhavak'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

final _empty = find.text('No trips shared with you');
final _sharedTitle = find.text('Shared trip with you');

/// The heading, not the tab of the same name.
final _followingTitle = find.descendant(
  of: find.byType(ListView),
  matching: find.text('Following', skipOffstage: false),
  skipOffstage: false,
);

/// The followed member's row, not a trip card with the same name.
Finder _row(String name) =>
    find.widgetWithText(PersonTile, name, skipOffstage: false);

Finder _card(String name) =>
    find.descendant(of: find.byType(AppCard), matching: find.text(name));

/// Taps "Remove" in [name]'s row and answers the question with [answer].
Future<void> _remove(WidgetTester tester, String name, String answer) async {
  final button = find.descendant(
    of: _row(name),
    matching: find.text('Remove', skipOffstage: false),
    skipOffstage: false,
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(find.text('Remove $name?'), findsOneWidget);
  expect(find.text('You will no longer see their trips.'), findsOneWidget);
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text(answer)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('active trips first, then completed and cancelled ones, each '
      'with name, places, status and start time', (tester) async {
    final trips = TripFakes();
    _share(
      trips,
      _trip(
        'old',
        status: SharedTripStatus.cancelled,
        to: 'Jomsom',
        ago: const Duration(days: 3),
      ),
    );
    _share(
      trips,
      _trip(
        'done',
        status: SharedTripStatus.completed,
        to: 'Butwal',
        ago: const Duration(days: 1),
      ),
    );
    // Started before the completed one ended, still running.
    _share(trips, _trip('now', ago: const Duration(days: 2)));
    await _open(tester, trips);

    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text('Shared trip with you'), findsOneWidget);
    expect(y('ACTIVE NOW'), lessThan(y('Pokhara')));
    expect(y('Pokhara'), lessThan(y('PAST TRIPS')));
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('From'), findsWidgets);
    expect(find.text('Started'), findsWidgets);
    expect(y('PAST TRIPS'), lessThan(y('Butwal')));
    expect(find.text('Completed'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Jomsom'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cancelled'), findsOneWidget);
    // Only the active trip says where its traveller is.
    expect(
      find.textContaining('Position from', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('a trip shared while the list is open appears by itself, and '
      'moves to past trips when it ends', (tester) async {
    final trips = TripFakes();
    await _open(tester, trips);
    expect(_sharedTitle, findsNothing);
    expect(_row('Sita'), findsOneWidget);

    _share(trips, _trip('t1'));
    trips.shared.pushList();
    await tester.pumpAndSettle();
    expect(_sharedTitle, findsOneWidget);
    expect(_card('Sita'), findsOneWidget);
    expect(find.text('ACTIVE NOW'), findsOneWidget);
    expect(trips.shared.watchedTrips, {'t1'});

    _share(trips, _trip('t1', status: SharedTripStatus.completed));
    trips.shared.pushList();
    await tester.pumpAndSettle();
    expect(find.text('ACTIVE NOW'), findsNothing);
    expect(find.text('PAST TRIPS'), findsOneWidget);

    // Sharing taken away: gone.
    trips.shared.grants.remove('t1');
    trips.shared.pushList();
    await tester.pumpAndSettle();
    expect(_sharedTitle, findsNothing);
    expect(_row('Sita'), findsOneWidget);
  });

  testWidgets('without Realtime the trip still appears within the reload '
      'interval', (tester) async {
    final trips = TripFakes();
    await _open(tester, trips);
    _share(trips, _trip('t1'));
    await tester.pump(SharedWithMeNotifier.refetchEvery);
    await tester.pumpAndSettle();
    expect(_card('Sita'), findsOneWidget);
  });

  testWidgets('a change that arrives during a load is not missed', (
    tester,
  ) async {
    final trips = TripFakes();
    await _open(tester, trips);
    final gate = trips.shared.listGate = Completer<void>();
    final before = trips.shared.listCount;
    trips.shared
      ..pushList()
      ..pushList();
    await tester.pump();
    trips.shared.pushList();
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(trips.shared.listCount, before + 2);
  });

  testWidgets('loading, then an error that does not look like an empty list, '
      'then retry', (tester) async {
    final trips = TripFakes();
    final gate = trips.shared.listGate = Completer<void>();
    trips.shared.failWith = const SessionExpiredFailure();
    await _open(tester, trips, settle: false);
    expect(find.text('Loading shared trips…'), findsOneWidget);
    expect(_empty, findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(_empty, findsNothing);
    expect(find.textContaining('Please sign in again'), findsOneWidget);

    trips.shared.failWith = null;
    _share(trips, _trip('t1'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(_card('Sita'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the list and says it may be old', (
    tester,
  ) async {
    final trips = TripFakes();
    _share(trips, _trip('t1'));
    await _open(tester, trips);
    trips.shared.failWith = const NetworkFailure();
    trips.shared.pushList();
    await tester.pumpAndSettle();
    expect(_card('Sita'), findsOneWidget);
    expect(find.textContaining('may be out of date'), findsOneWidget);

    trips.shared.failWith = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may be out of date'), findsNothing);
  });

  testWidgets('names that cannot load do not hide the trips', (tester) async {
    final trips = TripFakes();
    _share(trips, _trip('t1'));
    trips.family.failWith = const NetworkFailure();
    await _open(tester, trips, settle: false);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Family member'), findsOneWidget);
    expect(find.text('Pokhara'), findsOneWidget);
  });

  testWidgets('a past trip opens with its route but no location', (
    tester,
  ) async {
    final trips = TripFakes();
    _share(trips, _trip('t1', status: SharedTripStatus.completed));
    await _open(tester, trips);
    await tester.tap(_card('Sita'));
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.textContaining('no longer shown'), findsOneWidget);
    expect(find.text('Live'), findsNothing);
    expect(find.textContaining('position'), findsNothing);
    expect(find.text('27.70001, 85.30002'), findsNothing);
    expect(trips.shared.isWatching('t1'), isFalse);
  });

  testWidgets('an active trip shows its planned route before the first '
      'position', (tester) async {
    final trips = TripFakes();
    _share(trips, _trip('t1'));
    trips.shared.points['t1'] = [];
    await _open(tester, trips);
    await tester.tap(_card('Sita'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(trips.shared.isWatching('t1'), isTrue);
  });

  testWidgets('following nobody: the empty state, as before', (tester) async {
    await _open(tester, TripFakes(), follow: false);
    expect(find.text('Shared with you'), findsOneWidget);
    expect(_empty, findsOneWidget);
    expect(find.text('Family & invite codes'), findsOneWidget);
    expect(_followingTitle, findsNothing);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('following members without shared trips: only the list, with '
      'the known fields', (tester) async {
    final trips = TripFakes();
    trips.family.members_.addAll([
      FakeFamilyRepository.traveller(
        'sita-id',
        'Sita',
        relation: 'Mother',
        phone: '+9779800000001',
      ),
      FakeFamilyRepository.traveller('hari-id', 'Hari'),
      // Follows me; I do not follow them.
      FakeFamilyRepository.guardian('aama-id', 'Aama'),
    ]);
    await _open(tester, trips);
    expect(_empty, findsNothing);
    expect(_sharedTitle, findsNothing);
    expect(_followingTitle, findsOneWidget);
    expect(
      find.text('Added you as: Mother\nContact: +9779800000001'),
      findsOneWidget,
    );
    expect(tester.widget<PersonTile>(_row('Hari')).subtitle, isEmpty);
    expect(find.text('Aama'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Family & invite codes')).dy,
      greaterThan(tester.getBottomLeft(_row('Hari')).dy),
    );
  });

  testWidgets('Remove asks, then takes the member and their active trip away '
      'at once; after the last one the empty state is back', (tester) async {
    final trips = TripFakes();
    trips.family.members_.addAll([
      FakeFamilyRepository.traveller('sita-id', 'Sita'),
      FakeFamilyRepository.traveller('hari-id', 'Hari'),
    ]);
    _share(trips, _trip('t1'));
    await _open(tester, trips);
    expect(
      tester.getTopLeft(_card('Sita')).dy,
      lessThan(tester.getTopLeft(_followingTitle).dy),
    );
    expect(_row('Sita'), findsOneWidget, reason: 'sharing members too');

    await _remove(tester, 'Sita', 'Cancel');
    expect(trips.family.members_, hasLength(2));
    expect(_row('Sita'), findsOneWidget);

    // The reload hangs: the removal must not wait for it. (The server has
    // revoked the trip with the link.)
    final gate = trips.shared.listGate = Completer<void>();
    await _remove(tester, 'Sita', 'Remove');
    expect(trips.family.members_.single.name, 'Hari');
    expect(find.text('Sita', skipOffstage: false), findsNothing);
    expect(_sharedTitle, findsNothing);
    expect(_row('Hari'), findsOneWidget);
    trips.shared.grants.remove('t1');
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Sita', skipOffstage: false), findsNothing);

    await _remove(tester, 'Hari', 'Remove');
    expect(_empty, findsOneWidget);
    expect(_followingTitle, findsNothing);
  });

  testWidgets('Remove while offline keeps the member and the trip, and says '
      'why', (tester) async {
    final trips = TripFakes();
    _share(trips, _trip('t1'));
    await _open(tester, trips);
    trips.family.failWith = const NetworkFailure();
    await _remove(tester, 'Sita', 'Remove');
    expect(find.textContaining('Sita was not removed.'), findsOneWidget);
    expect(trips.family.members_, hasLength(1));
    expect(_row('Sita'), findsOneWidget);
    expect(find.text('Pokhara', skipOffstage: false), findsOneWidget);

    trips.family.failWith = null;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _remove(tester, 'Sita', 'Remove');
    expect(trips.family.members_, isEmpty);
  });

  testWidgets('a family list that cannot load is not shown as following '
      'nobody', (tester) async {
    final trips = TripFakes();
    trips.family.failWith = const NetworkFailure();
    await _open(tester, trips, settle: false);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(_empty, findsNothing);
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    expect(find.text('Family & invite codes'), findsOneWidget);
  });
}

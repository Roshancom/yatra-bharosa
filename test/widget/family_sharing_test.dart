import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/family/domain/entities/shared_trip.dart';
import 'package:yatra_bharosa/features/family/domain/repositories/shared_trip_repository.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_status.dart';
import 'package:yatra_bharosa/features/family/presentation/controllers/sharing_controllers.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/trip_format.dart';

import '../fakes/fake_family.dart';
import '../helpers/test_app.dart';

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

Future<void> _openFamily(WidgetTester tester) async {
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await _tapVisible(tester, find.text('Family & invite codes'));
}

SharedTrip _sharedTrip({DateTime? syncedAt}) => SharedTrip(
  id: 'trip-1',
  travellerId: 'sita-id',
  originLabel: 'Kathmandu',
  destinationLabel: 'Pokhara',
  status: SharedTripStatus.active,
  startedAt: testNow.subtract(const Duration(hours: 1)),
  // Test coordinates only.
  lastLat: 27.70001,
  lastLng: 85.30002,
  lastPointAt: syncedAt ?? testNow.subtract(const Duration(seconds: 40)),
  lastSyncedAt: syncedAt ?? testNow.subtract(const Duration(seconds: 30)),
  pointCount: 1,
);

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('a traveller invites family: the code is shown once and the '
      'invite is listed until cancelled', (tester) async {
    final trips = TripFakes();
    await _openSignedIn(tester, trips);
    await _openFamily(tester);

    expect(find.textContaining('Nobody yet. Invite'), findsOneWidget);
    await tester.tap(find.text('Invite a family member'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Aama');
    await tester.enterText(find.byType(TextFormField).last, 'Mother');
    await tester.tap(find.text('Create code'));
    await tester.pumpAndSettle();

    expect(find.text('ABCDE-FGH2J'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Aama'), findsOneWidget);
    expect(find.text('ABCDE-FGH2J'), findsNothing);

    await _tapVisible(tester, find.text('Cancel invite'));
    expect(trips.family.invites, isEmpty);
    expect(find.text('Aama'), findsNothing);
  });

  testWidgets('an invite needs a name and a relation: empty and spaces-only '
      'are refused, valid values are trimmed', (tester) async {
    final trips = TripFakes();
    await _openSignedIn(tester, trips);
    await _openFamily(tester);
    await tester.tap(find.text('Invite a family member'));
    await tester.pumpAndSettle();
    final name = find.byType(TextFormField).first;
    final relation = find.byType(TextFormField).last;

    Future<void> submit(String nameText, String relationText) async {
      await tester.enterText(name, nameText);
      await tester.enterText(relation, relationText);
      await tester.tap(find.text('Create code'));
      await tester.pumpAndSettle();
    }

    void expectRefused({required bool nameError, required bool relationError}) {
      expect(
        find.descendant(of: name, matching: find.text('Name is required')),
        nameError ? findsOneWidget : findsNothing,
      );
      expect(
        find.descendant(
          of: relation,
          matching: find.text('Relation is required'),
        ),
        relationError ? findsOneWidget : findsNothing,
      );
      expect(trips.family.invites, isEmpty);
      expect(find.byKey(const Key('invite-code')), findsNothing);
    }

    await submit('', '');
    expectRefused(nameError: true, relationError: true);
    await submit('   ', '   ');
    expectRefused(nameError: true, relationError: true);
    await submit('Aama', '  ');
    expectRefused(nameError: false, relationError: true);
    await submit('  ', 'Mother');
    expectRefused(nameError: true, relationError: false);

    await submit('  Aama ', ' Mother  ');
    expect(find.byKey(const Key('invite-code')), findsOneWidget);
    expect(trips.family.invites.single.label, 'Aama');
    expect(trips.family.invites.single.relation, 'Mother');
  });

  testWidgets('a family member accepts a code; a wrong code is explained', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.validCodes['K7M2P-Q9RX4'] = FakeFamilyRepository.traveller(
      'sita-id',
      'Sita',
    );
    await _openSignedIn(tester, trips);
    await _openFamily(tester);

    await tester.tap(find.text('I have an invite code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'WRONG-CODE1');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.textContaining('That code is not valid'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'k7m2p-q9rx4');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You are now family of Sita'), findsOneWidget);
    expect(find.text('Sita'), findsOneWidget);
  });

  testWidgets('removing a family member asks first, then removes the link', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.members_.add(FakeFamilyRepository.guardian('aama-id', 'Aama'));
    await _openSignedIn(tester, trips);
    await _openFamily(tester);

    await tester.tap(find.byTooltip('Remove Aama'));
    await tester.pumpAndSettle();
    expect(find.textContaining('immediately lose access'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(trips.family.members_, isEmpty);
    expect(find.text('Aama'), findsNothing);
  });

  testWidgets('starting a trip with a chosen family member shares it', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.members_.addAll([
      FakeFamilyRepository.guardian('aama-id', 'Aama'),
      FakeFamilyRepository.guardian('dai-id', 'Dai'),
    ]);
    await _openSignedIn(tester, trips);

    // Nobody is chosen by default.
    expect(find.text('Share'), findsNWidgets(2));
    await _tapVisible(tester, find.text('Aama'));
    await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    await _tapVisible(tester, find.text('Start travel'));

    final trip = trips.repository.all.single;
    expect(trips.sharing.shares[trip.id], {'aama-id'});
    expect(trip.shareState, ShareState.active);
    expect(find.text('Trip shared with 1.'), findsOneWidget);
    expect(find.text('Family sharing'), findsOneWidget);
    expect(find.text('Shared'), findsOneWidget);
  });

  testWidgets('if sharing fails the trip still records and says why', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.members_.add(FakeFamilyRepository.guardian('aama-id', 'Aama'));
    trips.sharing.failWith = const NetworkFailure();
    await _openSignedIn(tester, trips);
    await _tapVisible(tester, find.text('Aama'));
    await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    await _tapVisible(tester, find.text('Start travel'));

    final trip = trips.repository.all.single;
    expect(trip.phase, TripPhase.recording);
    expect(trip.shareState, ShareState.none);
    expect(find.textContaining('sharing failed'), findsOneWidget);
    expect(find.text('Not shared'), findsOneWidget);
  });

  testWidgets('the traveller shares from the live trip, then stops sharing', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.members_.add(FakeFamilyRepository.guardian('aama-id', 'Aama'));
    await _openSignedIn(tester, trips);
    await pickPlace(tester, field: 'FROM', name: 'Kathmandu');
    await pickPlace(tester, field: 'DESTINATION', name: 'Pokhara');
    await _tapVisible(tester, find.text('Start travel'));
    final id = trips.repository.all.single.id;

    await _tapVisible(tester, find.text('Share with family'));
    await tester.tap(find.text('Aama').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share with 1'));
    await tester.pumpAndSettle();
    expect(trips.sharing.shares[id], {'aama-id'});
    expect(find.text('Aama'), findsOneWidget, reason: 'listed as shared with');

    await _tapVisible(tester, find.text('Stop sharing'));
    await tester.tap(find.widgetWithText(TextButton, 'Stop sharing'));
    await tester.pumpAndSettle();
    expect(trips.sharing.shares[id], isEmpty);
    expect(trips.repository.all.single.shareState, ShareState.stopped);
    expect(find.text('Not shared'), findsOneWidget);
    expect(trips.repository.all.single.phase, TripPhase.recording);
  });

  testWidgets('a guardian follows a shared trip live until sharing stops', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.family.members_.add(
      FakeFamilyRepository.traveller('sita-id', 'Sita'),
    );
    trips.shared
      ..trips['trip-1'] = _sharedTrip()
      ..grants['trip-1'] = TripShareGrant(
        tripId: 'trip-1',
        sharedAt: testNow.subtract(const Duration(hours: 1)),
      )
      ..points['trip-1'] = [
        SharedPoint(
          id: 'p1',
          recordedAt: testNow.subtract(const Duration(seconds: 40)),
          lat: 27.70001,
          lng: 85.30002,
        ),
      ];
    await _openSignedIn(tester, trips);
    await tester.tap(find.text('Abhibhavak'));
    await tester.pumpAndSettle();

    expect(find.text('Shared with you'), findsOneWidget);
    expect(find.text('Sita'), findsOneWidget);
    expect(find.text('Kathmandu'), findsOneWidget);
    expect(find.text('Pokhara'), findsOneWidget);
    await tester.tap(find.text('Sita'));
    await tester.pumpAndSettle();

    expect(find.text('Live'), findsOneWidget);
    expect(find.text('27.70001, 85.30002'), findsOneWidget);
    expect(find.text('Last synchronised'), findsOneWidget);
    expect(find.textContaining('30 s ago'), findsWidgets);

    // The traveller's phone loses its connection for a while.
    trips.shared.push(
      'trip-1',
      const ConnectionChanged(LiveConnection.offline),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reconnecting'), findsOneWidget);
    expect(find.textContaining('You are not connected'), findsOneWidget);

    // The traveller stops sharing.
    final revoked = TripShareGrant(
      tripId: 'trip-1',
      sharedAt: testNow.subtract(const Duration(hours: 1)),
      revokedAt: testNow,
      endReason: ShareEndReason.stopped,
    );
    trips.shared.grants['trip-1'] = revoked;
    trips.shared.push('trip-1', const ConnectionChanged(LiveConnection.live));
    await tester.pumpAndSettle();
    expect(find.text('Sharing stopped'), findsOneWidget);
    expect(find.text('27.70001, 85.30002'), findsNothing);
  });

  testWidgets('a guardian sees when the traveller has not synced for long', (
    tester,
  ) async {
    final trips = TripFakes();
    trips.shared
      ..trips['trip-1'] = _sharedTrip(
        syncedAt: testNow.subtract(const Duration(minutes: 25)),
      )
      ..grants['trip-1'] = TripShareGrant(
        tripId: 'trip-1',
        sharedAt: testNow.subtract(const Duration(hours: 1)),
      );
    await _openSignedIn(tester, trips);
    await tester.tap(find.text('Abhibhavak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Family member'));
    await tester.pumpAndSettle();

    expect(find.text('No recent update'), findsOneWidget);
    expect(find.textContaining('Last known position is from'), findsOneWidget);
  });

  testWidgets('offline, the traveller sees points kept on the phone and the '
      'next retry', (tester) async {
    final trips = TripFakes();
    final trip = trips.repository.seed(
      RecordedTrip(
        id: 'trip-1',
        originLabel: 'Kathmandu',
        destinationLabel: 'Pokhara',
        phase: TripPhase.recording,
        startedAt: testNow.subtract(const Duration(hours: 1)),
        shareState: ShareState.active,
        lastUploadedAt: testNow.subtract(const Duration(minutes: 30)),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await trips.repository.appendPoint(
        TrackPoint(
          id: 'p$i',
          tripId: trip.id,
          segment: 0,
          recordedAt: testNow.subtract(Duration(minutes: 3 - i)),
          latitude: 27.7,
          longitude: 85.3,
          accuracyM: 5,
        ),
        distanceDeltaM: 10,
      );
    }
    usePhoneViewport(tester);
    final fakes = signedInFakes();
    await pumpApp(
      tester,
      buildTestApp(
        auth: fakes.auth,
        profiles: fakes.profiles,
        trips: trips,
        overrides: [
          syncStatusProvider.overrideWith(
            (ref) => Stream.value(
              SyncStatus(
                state: SyncState.offline,
                networkAvailable: false,
                lastFailure: const NetworkFailure(),
                nextAttemptAt: testNow.add(const Duration(seconds: 40)),
                consecutiveFailures: 4,
              ),
            ),
          ),
        ],
      ),
    );

    if (find.text('Family sharing').evaluate().isEmpty) {
      await _tapVisible(tester, find.text('Open'));
    }
    await tester.ensureVisible(find.text('Family sharing'));
    expect(find.text('Offline, retry in 40 s'), findsOneWidget);
    expect(find.text('3 points'), findsOneWidget);
    expect(find.textContaining('(30 min ago)'), findsOneWidget);
    expect(find.textContaining('No internet. Points are kept'), findsOneWidget);
    expect(find.text('Retry now'), findsOneWidget);
  });

  testWidgets('a backlog arriving after time offline is shown as catching up, '
      'never as live', (tester) async {
    final trips = TripFakes();
    trips.shared
      ..trips['trip-1'] = SharedTrip(
        id: 'trip-1',
        travellerId: 'sita-id',
        originLabel: 'Kathmandu',
        destinationLabel: 'Pokhara',
        status: SharedTripStatus.active,
        startedAt: testNow.subtract(const Duration(hours: 1)),
        lastLat: 27.75,
        lastLng: 85.31,
        // Recorded offline 25 minutes ago, received just now.
        lastPointAt: testNow.subtract(const Duration(minutes: 25)),
        lastSyncedAt: testNow.subtract(const Duration(seconds: 5)),
      )
      ..grants['trip-1'] = TripShareGrant(
        tripId: 'trip-1',
        sharedAt: testNow.subtract(const Duration(hours: 1)),
      );
    await _openSignedIn(tester, trips);
    await tester.tap(find.text('Abhibhavak'));
    await tester.pumpAndSettle();
    expect(find.text('Catching up'), findsOneWidget);
    expect(find.text('Live'), findsNothing);
    await tester.tap(find.text('Family member'));
    await tester.pumpAndSettle();

    expect(find.text('Catching up'), findsOneWidget);
    expect(find.text('Live'), findsNothing);
    expect(find.textContaining('not live'), findsOneWidget);
    expect(find.text('Last known position'), findsOneWidget);
    expect(
      find.textContaining(
        TripFormat.formatClock(testNow.subtract(const Duration(minutes: 25))),
      ),
      findsWidgets,
    );
  });
}

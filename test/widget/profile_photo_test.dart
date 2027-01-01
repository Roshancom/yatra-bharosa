import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/widgets/person_tile.dart';
import 'package:yatra_bharosa/features/profile_photo/presentation/editable_profile_photo.dart';
import 'package:yatra_bharosa/features/profile_photo/profile_photo_di.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';

import '../fakes/fake_family.dart';
import '../helpers/test_app.dart';

void main() {
  setUpAll(preloadTestFonts);

  /// Decoding and processing pictures needs real time.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
  }

  testWidgets('a photo chosen from the gallery is cropped, shown at once and '
      'uploaded; it can be removed', (tester) async {
    usePhoneViewport(tester);
    final trips = TripFakes();
    trips.photoStorage.offline = true;
    final fakes = signedInFakes();
    final picture = img.encodeJpg(
      img.Image(width: 600, height: 400)..clear(img.ColorRgb8(200, 30, 30)),
    );
    await pumpApp(
      tester,
      buildTestApp(
        auth: fakes.auth,
        profiles: fakes.profiles,
        trips: trips,
        overrides: [
          photoPickerProvider.overrideWithValue((source) async => picture),
        ],
      ),
    );
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final avatar = find.byKey(const Key('change-photo'));
    Finder inAvatar(Finder matching) =>
        find.descendant(of: avatar, matching: matching);
    expect(inAvatar(find.text('S')), findsOneWidget);

    await tester.tap(avatar);
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Remove photo'), findsNothing);
    await tester.tap(find.text('Choose from gallery'));
    await tester.pump();
    await until(tester, () => find.text('Use photo').evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Use photo'));
    await until(
      tester,
      () => inAvatar(find.byType(Image)).evaluate().isNotEmpty,
    );
    expect(inAvatar(find.text('S')), findsNothing);
    expect(find.text('Photo waiting to upload'), findsOneWidget);
    expect(trips.photoStorage.files, isEmpty);

    // The network returns.
    trips.photoStorage.offline = false;
    final sync = ProviderScope.containerOf(tester.element(avatar))
        .read(profilePhotoSyncProvider)!;
    expect((await sync.syncNow()).ok, isTrue);
    await tester.pumpAndSettle();
    final path = fakes.profiles.profiles.values.single.photoPath!;
    final uploaded = img.decodeJpg(trips.photoStorage.files[path]!)!;
    expect((uploaded.width, uploaded.height), (400, 400));
    expect(find.text('Photo waiting to upload'), findsNothing);
    expect(inAvatar(find.byType(Image)), findsOneWidget);

    await tester.tap(avatar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(inAvatar(find.text('S')), findsOneWidget);
    await sync.syncNow();
    await tester.pumpAndSettle();
    expect(trips.photoStorage.files, isEmpty);
    expect(fakes.profiles.profiles.values.single.photoPath, isNull);
  });

  testWidgets('"Shared with" shows the thumbnail, or the initial without a '
      'photo', (tester) async {
    usePhoneViewport(tester);
    final trips = TripFakes();
    trips.photoStorage.files['aama-id/p1_thumb.jpg'] = img.encodeJpg(
      img.Image(width: 8, height: 8),
    );
    trips.family.members_.addAll([
      FakeFamilyRepository.guardian(
        'aama-id',
        'Aama',
        photoPath: 'aama-id/p1.jpg',
      ),
      FakeFamilyRepository.guardian('dai-id', 'Dai'),
    ]);
    trips.sharing.shares['trip-1'] = {'aama-id', 'dai-id'};
    trips.repository.seed(
      RecordedTrip(
        id: 'trip-1',
        originLabel: 'Kathmandu',
        destinationLabel: 'Pokhara',
        phase: TripPhase.recording,
        startedAt: testNow,
        shareState: ShareState.active,
        shareWith: const {'aama-id', 'dai-id'},
      ),
    );
    final fakes = signedInFakes();
    await pumpApp(
      tester,
      buildTestApp(auth: fakes.auth, profiles: fakes.profiles, trips: trips),
    );
    if (find.text('End trip').evaluate().isEmpty) {
      await tester.ensureVisible(find.text('Open'));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }
    Finder photoOf(String name) => find.descendant(
      of: find.widgetWithText(PersonTile, name),
      matching: find.byType(Image),
    );
    expect(photoOf('Aama'), findsOneWidget);
    expect(photoOf('Dai'), findsNothing);
    expect(find.text('D'), findsOneWidget);
    expect(trips.photoStorage.downloads, 1);
    expect(trips.photoFiles.cached.keys, ['aama-id/p1_thumb.jpg']);
  });
}

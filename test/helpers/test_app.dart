import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/app/app.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/core/database/database_providers.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/auth_di.dart';
import 'package:yatra_bharosa/features/auth/domain/repositories/auth_repository.dart';
import 'package:yatra_bharosa/features/auth/domain/repositories/profile_repository.dart';
import 'package:yatra_bharosa/core/map/map_tile_config.dart';
import 'package:yatra_bharosa/features/places/places_di.dart';
import 'package:yatra_bharosa/features/profile_photo/data/memory_photo_files.dart';
import 'package:yatra_bharosa/features/profile_photo/profile_photo_di.dart';
import 'package:yatra_bharosa/features/settings/settings_di.dart';
import 'package:yatra_bharosa/features/trips/presentation/controllers/trip_tracking_controllers.dart';
import 'package:yatra_bharosa/features/trips/trips_di.dart';

import 'package:yatra_bharosa/features/family/family_di.dart';

import '../fakes/fake_auth_repository.dart';
import '../fakes/fake_family.dart';
import '../fakes/fake_location_service.dart';
import '../fakes/fake_places.dart';
import '../fakes/fake_profile_photo.dart';
import '../fakes/fake_profile_repository.dart';
import '../fakes/fake_recorded_trip_repository.dart';
import '../fakes/fake_tracking_service.dart';
import '../fakes/in_memory_settings_repository.dart';

/// Fixed "now" for widget tests (no ticking clock, so pumpAndSettle settles).
final testNow = DateTime.utc(2026, 12, 22, 9, 30);

/// GPS, tracker and trip storage doubles shared by one test app.
class TripFakes {
  TripFakes({LocationAccessProblem? locationProblem})
    : location = FakeLocationService(problem: locationProblem);

  final repository = FakeRecordedTripRepository();
  final FakeLocationService location;
  final tracker = FakeTrackingService();

  // Place search and routing (network services faked).
  final places = FakePlaceSearchRepository();
  final routes = FakeRouteRepository();

  // Family sharing (server side faked).
  final family = FakeFamilyRepository();
  final sharing = FakeTripSharingRemote();
  final shared = FakeSharedTripRepository();

  // Profile photos (server and phone storage faked).
  final photoStorage = FakePhotoStorage();
  final photoFiles = MemoryPhotoFiles();
  final keyValues = InMemoryKeyValueStore();
}

/// Environment used by widget tests: dev flavour, demo data, no Supabase.
final testEnv = AppEnv.parse(const {'APP_ENV': 'dev', 'USE_DEMO_DATA': 'true'});

/// Builds the app the same way `bootstrap()` does, with test doubles for
/// infrastructure (no SQLite file, no network).
///
/// [auth] and [profiles] default to empty fakes (signed out). Reuse the same
/// instances across two calls to simulate restarting the app.
Widget buildTestApp({
  List overrides = const [],
  AuthRepository? auth,
  ProfileRepository? profiles,
  AppEnv? env,
  TripFakes? trips,
}) {
  GoogleFonts.config.allowRuntimeFetching = false;
  final t = trips ?? TripFakes();
  return ProviderScope(
    overrides: [
      appEnvProvider.overrideWithValue(env ?? testEnv),
      authRepositoryProvider.overrideWithValue(auth ?? FakeAuthRepository()),
      profileRepositoryProvider.overrideWithValue(
        profiles ?? FakeProfileRepository(),
      ),
      settingsRepositoryProvider.overrideWithValue(
        InMemorySettingsRepository(),
      ),
      recordedTripRepositoryProvider.overrideWithValue(t.repository),
      deviceTripRepositoryProvider.overrideWithValue(t.repository),
      locationServiceProvider.overrideWithValue(t.location),
      trackingServiceProvider.overrideWithValue(t.tracker),
      tripShareStoreProvider.overrideWithValue(t.repository),
      familyRepositoryProvider.overrideWithValue(t.family),
      tripSharingRemoteProvider.overrideWithValue(t.sharing),
      sharedTripRepositoryProvider.overrideWithValue(t.shared),
      keyValueStoreProvider.overrideWithValue(t.keyValues),
      photoStorageProvider.overrideWithValue(t.photoStorage),
      photoFilesProvider.overrideWithValue(t.photoFiles),
      clockTickProvider.overrideWith((ref) => Stream.value(testNow)),
      mapTilesEnabledProvider.overrideWithValue(false),
      placeSearchRepositoryProvider.overrideWithValue(t.places),
      routeRepositoryProvider.overrideWithValue(t.routes),
      ...overrides.cast(),
    ],
    child: const YatraBharosaApp(),
  );
}

/// A signed-in user with a saved profile, as after a previous session.
({FakeAuthRepository auth, FakeProfileRepository profiles}) signedInFakes({
  String email = 'sita@example.com',
}) {
  final auth = FakeAuthRepository();
  final profiles = FakeProfileRepository();
  final user = auth.seedSignedIn(email: email);
  profiles.seed(FakeProfileRepository.sample(user.id));
  return (auth: auth, profiles: profiles);
}

/// Sets the 390x844 phone viewport used by the v1 design.
void usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Loads the bundled Inter fonts before any test pumps a widget. Call from
/// `setUpAll`.
///
/// google_fonts loads font files asynchronously and the engine then sends a
/// "fonts changed" message. If that lands after a test ended, Flutter reports
/// a stray frame callback and fails the test, so load them up front.
Future<void> preloadTestFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final weight in [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ]) {
    GoogleFonts.inter(fontWeight: weight);
  }
  await GoogleFonts.pendingFonts();
}

/// On Start travel: opens the picker from [field] (FROM or DESTINATION),
/// searches for [name], chooses it and confirms.
Future<void> pickPlace(
  WidgetTester tester, {
  required String field,
  required String name,
  bool settle = true,
}) async {
  await tester.ensureVisible(find.text(field));
  await tester.pumpAndSettle();
  await tester.tap(find.text(field));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('place-search')), name);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Confirm'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> pumpApp(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

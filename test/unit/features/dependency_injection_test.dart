import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/database/database_providers.dart';
import 'package:yatra_bharosa/core/domain/app_mode.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/error/error_mapper.dart';
import 'package:yatra_bharosa/core/network/supabase_providers.dart';
import 'package:yatra_bharosa/features/auth/auth_di.dart';
import 'package:yatra_bharosa/features/auth/data/unavailable_auth_repository.dart';
import 'package:yatra_bharosa/features/family/family_di.dart';
import 'package:yatra_bharosa/features/following/following_di.dart';
import 'package:yatra_bharosa/features/guardians/guardians_di.dart';
import 'package:yatra_bharosa/features/settings/presentation/app_mode_controller.dart';
import 'package:yatra_bharosa/features/settings/settings_di.dart';
import 'package:yatra_bharosa/features/trips/data/demo/demo_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/data/device/geolocator_location_service.dart';
import 'package:yatra_bharosa/features/trips/data/local/drift_recorded_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/trips_di.dart';

import '../../fakes/in_memory_settings_repository.dart';

/// Reads [provider] and returns the [AppFailure] the UI would see.
AppFailure? _failureOf(
  ProviderContainer c,
  ProviderListenable<Object?> provider,
) {
  try {
    c.read(provider);
    return null;
  } catch (error) {
    return ErrorMapper.map(error);
  }
}

ProviderContainer _container(Map<String, String> env, {List extra = const []}) {
  return ProviderContainer.test(
    overrides: [
      appEnvProvider.overrideWithValue(AppEnv.parse(env)),
      ...extra.cast(),
    ],
  );
}

void main() {
  test('demo implementations are bound when USE_DEMO_DATA=true', () {
    final c = _container(const {'USE_DEMO_DATA': 'true'});
    expect(c.read(tripRepositoryProvider), isA<DemoTripRepository>());
    expect(c.read(followingRepositoryProvider).getFollowedYatris(), isNotEmpty);
  });

  test('without demo data, unimplemented features fail explicitly', () {
    final c = _container(const {'USE_DEMO_DATA': 'false'});
    for (final provider in [
      tripRepositoryProvider,
      guardianRepositoryProvider,
      followingRepositoryProvider,
    ]) {
      expect(
        _failureOf(c, provider),
        isA<FeatureUnavailableFailure>(),
        reason: provider.toString(),
      );
    }
  });

  test('GPS trip recording is real in every flavour (no demo binding)', () {
    for (final demo in ['true', 'false']) {
      final c = _container(
        {'USE_DEMO_DATA': demo},
        extra: [
          appDatabaseProvider.overrideWithValue(
            AppDatabase(NativeDatabase.memory()),
          ),
        ],
      );
      addTearDown(() => c.read(appDatabaseProvider).close());
      expect(
        c.read(recordedTripRepositoryProvider),
        isA<DriftRecordedTripRepository>(),
      );
      expect(c.read(locationServiceProvider), isA<GeolocatorLocationService>());
    }
  });

  test('without Supabase config nobody can sign in (no demo bypass)', () async {
    for (final demo in ['true', 'false']) {
      final c = _container({'USE_DEMO_DATA': demo});
      final auth = c.read(authRepositoryProvider);
      expect(auth, isA<UnavailableAuthRepository>());
      expect(auth.currentUser, isNull);
      await expectLater(
        auth.signInWithEmail(email: 'a@b.co', password: 'x'),
        throwsA(isA<ConfigurationFailure>()),
      );
    }
  });

  test('profile repository needs the Supabase client', () {
    final c = _container(const {});
    expect(
      _failureOf(c, profileRepositoryProvider),
      isA<ConfigurationFailure>(),
    );
  });

  test('family sharing is never demo data: it needs Supabase', () {
    for (final demo in ['true', 'false']) {
      final c = _container({'USE_DEMO_DATA': demo});
      for (final provider in [
        familyRepositoryProvider,
        tripSharingRemoteProvider,
        sharedTripRepositoryProvider,
        tripShareSyncProvider,
      ]) {
        expect(
          _failureOf(c, provider),
          isA<ConfigurationFailure>(),
          reason: '$provider (demo=$demo)',
        );
      }
    }
  });

  test('Supabase client requires configuration', () {
    final c = _container(const {});
    expect(_failureOf(c, supabaseClientProvider), isA<ConfigurationFailure>());
  });

  test(
    'app mode starts from the restored value and persists changes',
    () async {
      final settings = InMemorySettingsRepository();
      final c = _container(
        const {},
        extra: [
          settingsRepositoryProvider.overrideWithValue(settings),
          initialAppModeProvider.overrideWithValue(AppMode.abhibhavak),
        ],
      );
      expect(c.read(appModeProvider), AppMode.abhibhavak);
      c.read(appModeProvider.notifier).setMode(AppMode.yatri);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(appModeProvider), AppMode.yatri);
      expect(settings.savedMode, AppMode.yatri);
    },
  );
}

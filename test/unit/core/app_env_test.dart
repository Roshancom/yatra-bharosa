import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';

String _fakeJwt(Map<String, Object> payload) {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(payload)}.signature';
}

void main() {
  const supabase = {
    'SUPABASE_URL': 'https://abc.supabase.co',
    'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_123',
  };

  test('empty config defaults to dev with demo data and OSM tiles', () {
    final env = AppEnv.parse(const {});
    expect(env.environment, AppEnvironment.dev);
    expect(env.useDemoData, isTrue);
    expect(env.isSupabaseConfigured, isFalse);
    expect(env.osmTileUrlTemplate, AppEnv.defaultOsmTileUrl);
  });

  test('place and route servers default to the public ones, https only', () {
    final env = AppEnv.parse(const {'OSRM_URL': 'https://osrm.example.com/'});
    expect(env.photonUrl, AppEnv.defaultPhotonUrl);
    expect(env.osrmUrl, 'https://osrm.example.com');
    expect(
      () => AppEnv.parse(const {'PHOTON_URL': 'http://photon.example.com'}),
      throwsA(isA<ConfigurationFailure>()),
    );
  });

  test('prod defaults demo data off and requires Supabase', () {
    expect(
      () => AppEnv.parse(const {'APP_ENV': 'prod'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    final env = AppEnv.parse({...supabase, 'APP_ENV': 'prod'});
    expect(env.useDemoData, isFalse);
    expect(env.isProduction, isTrue);
  });

  test('prod rejects demo data', () {
    expect(
      () => AppEnv.parse({
        ...supabase,
        'APP_ENV': 'prod',
        'USE_DEMO_DATA': 'true',
      }),
      throwsA(isA<ConfigurationFailure>()),
    );
  });

  test('URL and key must be set together', () {
    expect(
      () => AppEnv.parse(const {'SUPABASE_URL': 'https://abc.supabase.co'}),
      throwsA(isA<ConfigurationFailure>()),
    );
  });

  test('rejects secret and service_role keys', () {
    expect(
      () => AppEnv.parse({
        ...supabase,
        'SUPABASE_PUBLISHABLE_KEY': 'sb_secret_x',
      }),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () => AppEnv.parse({
        ...supabase,
        'SUPABASE_PUBLISHABLE_KEY': _fakeJwt({'role': 'service_role'}),
      }),
      throwsA(isA<ConfigurationFailure>()),
    );
    // A legacy anon JWT is fine.
    final env = AppEnv.parse({
      ...supabase,
      'SUPABASE_PUBLISHABLE_KEY': _fakeJwt({'role': 'anon'}),
    });
    expect(env.isSupabaseConfigured, isTrue);
  });

  test('plain http is allowed only for a local dev stack', () {
    final local = {
      'SUPABASE_URL': 'http://10.0.2.2:54321',
      'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_123',
    };
    expect(AppEnv.parse(local).isSupabaseConfigured, isTrue);
    expect(
      () => AppEnv.parse({...local, 'APP_ENV': 'staging'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () => AppEnv.parse({...supabase, 'SUPABASE_URL': 'http://example.com'}),
      throwsA(isA<ConfigurationFailure>()),
    );
  });

  test('phone auth is off by default and needs Supabase to turn on', () {
    expect(AppEnv.parse(const {}).phoneAuthEnabled, isFalse);
    expect(
      AppEnv.parse({...supabase, 'PHONE_AUTH_ENABLED': 'true'})
          .phoneAuthEnabled,
      isTrue,
    );
    expect(
      () => AppEnv.parse(const {'PHONE_AUTH_ENABLED': 'true'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () => AppEnv.parse({...supabase, 'PHONE_AUTH_ENABLED': 'yes'}),
      throwsA(isA<ConfigurationFailure>()),
    );
  });

  test('rejects invalid flags and tile templates', () {
    expect(
      () => AppEnv.parse(const {'USE_DEMO_DATA': 'yes'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () => AppEnv.parse(const {'APP_ENV': 'qa'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () =>
          AppEnv.parse(const {'OSM_TILE_URL': 'http://tiles/{z}/{x}/{y}.png'}),
      throwsA(isA<ConfigurationFailure>()),
    );
    expect(
      () => AppEnv.parse(const {'OSM_TILE_URL': 'https://tiles/{z}.png'}),
      throwsA(isA<ConfigurationFailure>()),
    );
  });
}

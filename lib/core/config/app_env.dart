import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error/app_failure.dart';

/// Build flavour selected with `APP_ENV`.
enum AppEnvironment { dev, staging, prod }

/// Runtime configuration, read from compile-time `--dart-define` values.
///
/// Values come from `env/<flavour>.json` via
/// `flutter run --dart-define-from-file=env/dev.json` (see `env/example.json`).
/// Only public values belong here: the Supabase URL and the **publishable**
/// key. Secret keys are rejected by [AppEnv.parse].
final class AppEnv {
  const AppEnv({
    required this.environment,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.useDemoData,
    this.phoneAuthEnabled = false,
    required this.osmTileUrlTemplate,
    required this.osmUserAgentPackageName,
    this.photonUrl = defaultPhotonUrl,
    this.osrmUrl = defaultOsrmUrl,
  });

  static const defaultOsmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Public community servers: fine for development and light use, without
  /// any uptime guarantee. Use own or paid servers before a wide release.
  static const defaultPhotonUrl = 'https://photon.komoot.io';
  static const defaultOsrmUrl = 'https://router.project-osrm.org';
  static const defaultUserAgentPackageName = 'com.yatrabharosa.yatra_bharosa';

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabasePublishableKey;

  /// When true, features without a production implementation use the v1
  /// prototype's demo data sources. Never allowed in `prod`.
  final bool useDemoData;

  /// Shows phone-number OTP sign-in. Enable only once an SMS provider is
  /// configured in Supabase Auth, otherwise every attempt fails.
  final bool phoneAuthEnabled;
  final String osmTileUrlTemplate;
  final String osmUserAgentPackageName;

  /// Photon server for place search and address lookup.
  final String photonUrl;

  /// OSRM server for road routes.
  final String osrmUrl;

  bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  bool get isProduction => environment == AppEnvironment.prod;

  /// Reads the values compiled into this build. Each key must be a
  /// `const String.fromEnvironment` so the compiler can inline it.
  factory AppEnv.fromEnvironment() => AppEnv.parse(const {
    'APP_ENV': String.fromEnvironment('APP_ENV'),
    'SUPABASE_URL': String.fromEnvironment('SUPABASE_URL'),
    'SUPABASE_PUBLISHABLE_KEY': String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    ),
    'USE_DEMO_DATA': String.fromEnvironment('USE_DEMO_DATA'),
    'PHONE_AUTH_ENABLED': String.fromEnvironment('PHONE_AUTH_ENABLED'),
    'OSM_TILE_URL': String.fromEnvironment('OSM_TILE_URL'),
    'OSM_USER_AGENT_PACKAGE': String.fromEnvironment('OSM_USER_AGENT_PACKAGE'),
    'PHOTON_URL': String.fromEnvironment('PHOTON_URL'),
    'OSRM_URL': String.fromEnvironment('OSRM_URL'),
  });

  /// Parses and validates raw values. Throws [ConfigurationFailure] with a
  /// message naming the offending key; never includes key values.
  factory AppEnv.parse(Map<String, String> raw) {
    String value(String key) => (raw[key] ?? '').trim();

    final environment = _parseEnvironment(value('APP_ENV'));
    final url = value('SUPABASE_URL');
    final key = value('SUPABASE_PUBLISHABLE_KEY');
    final demoRaw = value('USE_DEMO_DATA');
    final useDemoData = switch (demoRaw) {
      '' => environment != AppEnvironment.prod,
      'true' => true,
      'false' => false,
      _ => throw const ConfigurationFailure(
        'USE_DEMO_DATA must be "true" or "false"',
      ),
    };
    final phoneAuthEnabled = switch (value('PHONE_AUTH_ENABLED')) {
      '' || 'false' => false,
      'true' => true,
      _ => throw const ConfigurationFailure(
        'PHONE_AUTH_ENABLED must be "true" or "false"',
      ),
    };
    final tileUrl = value('OSM_TILE_URL').isEmpty
        ? defaultOsmTileUrl
        : value('OSM_TILE_URL');
    final userAgent = value('OSM_USER_AGENT_PACKAGE').isEmpty
        ? defaultUserAgentPackageName
        : value('OSM_USER_AGENT_PACKAGE');

    if (url.isEmpty != key.isEmpty) {
      throw const ConfigurationFailure(
        'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY must be set together',
      );
    }
    if (url.isNotEmpty) {
      _validateSupabaseUrl(url, environment);
      _rejectSecretKey(key);
    }
    if (environment == AppEnvironment.prod) {
      if (url.isEmpty) {
        throw const ConfigurationFailure('prod builds require Supabase config');
      }
      if (useDemoData) {
        throw const ConfigurationFailure(
          'USE_DEMO_DATA must be false in prod builds',
        );
      }
    }
    if (phoneAuthEnabled && url.isEmpty) {
      throw const ConfigurationFailure(
        'PHONE_AUTH_ENABLED requires Supabase config',
      );
    }
    final tileUri = Uri.tryParse(tileUrl);
    if (tileUri == null ||
        tileUri.scheme != 'https' ||
        !['{z}', '{x}', '{y}'].every(tileUrl.contains)) {
      throw const ConfigurationFailure(
        'OSM_TILE_URL must be an https template containing {z}, {x} and {y}',
      );
    }

    return AppEnv(
      environment: environment,
      supabaseUrl: url,
      supabasePublishableKey: key,
      useDemoData: useDemoData,
      phoneAuthEnabled: phoneAuthEnabled,
      osmTileUrlTemplate: tileUrl,
      osmUserAgentPackageName: userAgent,
      photonUrl: _serviceUrl('PHOTON_URL', raw, defaultPhotonUrl),
      osrmUrl: _serviceUrl('OSRM_URL', raw, defaultOsrmUrl),
    );
  }

  /// An https base URL without a trailing slash; [fallback] when not set.
  static String _serviceUrl(
    String key,
    Map<String, String> raw,
    String fallback,
  ) {
    final value = (raw[key] ?? '').trim();
    if (value.isEmpty) return fallback;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw ConfigurationFailure('$key must be an https URL');
    }
    return value.replaceFirst(RegExp(r'/+$'), '');
  }

  static AppEnvironment _parseEnvironment(String raw) {
    if (raw.isEmpty) return AppEnvironment.dev;
    for (final env in AppEnvironment.values) {
      if (env.name == raw) return env;
    }
    throw const ConfigurationFailure(
      'APP_ENV must be one of dev, staging, prod',
    );
  }

  static void _validateSupabaseUrl(String url, AppEnvironment environment) {
    final uri = Uri.tryParse(url);
    final isLocalDev =
        environment == AppEnvironment.dev &&
        uri != null &&
        uri.scheme == 'http' &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
    if (uri == null ||
        uri.host.isEmpty ||
        !(uri.scheme == 'https' || isLocalDev)) {
      throw const ConfigurationFailure(
        'SUPABASE_URL must be https (http allowed only for a local dev stack)',
      );
    }
  }

  /// Refuses secret/service-role keys so they can never ship in the app
  /// (CLAUDE.md security rules).
  static void _rejectSecretKey(String key) {
    if (key.startsWith('sb_secret_')) {
      throw const ConfigurationFailure(
        'SUPABASE_PUBLISHABLE_KEY is a secret key; use the publishable key',
      );
    }
    final parts = key.split('.');
    if (parts.length == 3) {
      try {
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
        );
        if (payload is Map && payload['role'] == 'service_role') {
          throw const ConfigurationFailure(
            'SUPABASE_PUBLISHABLE_KEY is a service_role key; never ship it',
          );
        }
      } on FormatException {
        // Not a JWT; nothing to inspect.
      }
    }
  }
}

/// Configuration for this build. Overridden in tests.
final appEnvProvider = Provider<AppEnv>((ref) => AppEnv.fromEnvironment());

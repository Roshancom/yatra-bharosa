import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_env.dart';
import '../core/database/app_database.dart';
import '../core/database/database_providers.dart';
import '../core/database/key_value_store.dart';
import '../core/domain/app_mode.dart';
import '../core/error/error_mapper.dart';
import '../core/error/error_reporter.dart';
import '../core/network/supabase_providers.dart';
import '../features/settings/data/drift_settings_repository.dart';
import '../features/settings/presentation/app_mode_controller.dart';
import 'app.dart';
import 'startup_error_screen.dart';

/// Composition root: validates configuration, installs global error
/// handlers, opens infrastructure (Drift, Supabase) and starts the app.
Future<void> bootstrap({
  ErrorReporter reporter = const LoggingErrorReporter(),
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  _installGlobalErrorHandlers(reporter);
  // Lets the trip-recording service isolate send updates to the UI.
  // Native only: it uses ReceivePort/IsolateNameServer, which throw on the
  // web before runApp is reached (leaving a blank page). The web build has
  // no foreground tracking service.
  if (!kIsWeb) FlutterForegroundTask.initCommunicationPort();

  // Fonts are bundled in assets/fonts; never fetch them at runtime so the
  // app looks identical offline (offline-first requirement).
  GoogleFonts.config.allowRuntimeFetching = false;

  try {
    final env = AppEnv.fromEnvironment();
    final database = AppDatabase.open();
    final supabaseReady = await initializeSupabase(env);
    if (!supabaseReady) {
      reporter.report(
        'Supabase not configured; running ${env.useDemoData ? 'with demo data' : 'without backend'}',
        null,
        context: 'bootstrap',
      );
    }
    final initialMode = await _readInitialMode(database, reporter);

    runApp(
      ProviderScope(
        overrides: [
          appEnvProvider.overrideWithValue(env),
          appDatabaseProvider.overrideWithValue(database),
          errorReporterProvider.overrideWithValue(reporter),
          initialAppModeProvider.overrideWithValue(initialMode),
        ],
        observers: [ErrorReportingProviderObserver(reporter)],
        child: const YatraBharosaApp(),
      ),
    );
  } catch (error, stackTrace) {
    reporter.report(error, stackTrace, context: 'bootstrap', fatal: true);
    runApp(StartupErrorApp(failure: ErrorMapper.map(error)));
  }
}

Future<AppMode> _readInitialMode(
  AppDatabase database,
  ErrorReporter reporter,
) async {
  try {
    final repo = DriftSettingsRepository(KeyValueStore(database));
    return await repo.readLastAppMode() ?? AppMode.yatri;
  } catch (error, stackTrace) {
    // A settings read failure must not stop the app from starting.
    reporter.report(error, stackTrace, context: 'read initial app mode');
    return AppMode.yatri;
  }
}

/// Every uncaught error is reported; none replaces the running app.
///
/// v1 swapped the whole app for an error screen on any async error, which
/// would blank the UI mid-trip once real network calls exist.
void _installGlobalErrorHandlers(ErrorReporter reporter) {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    reporter.report(
      details.exception,
      details.stack,
      context: details.context?.toDescription() ?? 'flutter framework',
    );
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    reporter.report(error, stackTrace, context: 'uncaught async');
    return true;
  };

  if (kReleaseMode) {
    // Debug keeps Flutter's detailed red error box; release shows a calm,
    // local placeholder so one broken widget does not take over the screen.
    ErrorWidget.builder = (details) => const Material(
      color: Colors.transparent,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'This section could not be displayed.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

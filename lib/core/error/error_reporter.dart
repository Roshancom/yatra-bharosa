import 'dart:developer' as developer;

import 'package:drift/drift.dart' show DriftWrappedException;
// The web-safe library that exports it (drift/isolate.dart needs dart:isolate).
// ignore: experimental_member_use
import 'package:drift/remote.dart' show DriftRemoteException;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' show ClientException;
import 'package:sqlite3/common.dart' show SqliteException;
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;

import 'error_mapper.dart';

/// Destination for errors that are not handled where they occur.
///
/// The default implementation writes to the platform log. A crash-reporting
/// service (e.g. Sentry) can be added later as another implementation without
/// touching call sites. Implementations must not send personal data
/// (phone numbers, coordinates, names) off the device.
abstract interface class ErrorReporter {
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  });
}

/// Logs errors through `dart:developer`, visible in `flutter logs`/DevTools,
/// and in web debug builds also to the browser console.
final class LoggingErrorReporter implements ErrorReporter {
  const LoggingErrorReporter();

  @override
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  }) {
    final failure = ErrorMapper.map(error);
    developer.log(
      '${fatal ? 'FATAL ' : ''}${context ?? 'error'}: $failure',
      name: 'yatra_bharosa',
      error: failure.cause ?? error,
      stackTrace: stackTrace,
      level: fatal ? 1200 : 1000,
    );
    if (kIsWeb && kDebugMode) {
      debugPrint(
        '[yatra_bharosa] ${context ?? 'error'}: $failure\n'
        '${describe(failure.cause ?? error)}\n${stackTrace ?? ''}',
      );
    }
  }

  /// The technical details of [error]: for a server error its status or error
  /// code and response text. Request URLs and SQL parameters are left out,
  /// because they hold places and names.
  static String describe(Object error) => switch (error) {
    PostgrestException(
      :final code,
      :final message,
      :final details,
      :final hint,
    ) =>
      'Server error $code: $message (details: $details, hint: $hint)',
    AuthException(:final statusCode, :final code, :final message) =>
      'Auth error HTTP $statusCode, $code: $message',
    ClientException(:final message) => 'Request failed: $message',
    SqliteException(:final extendedResultCode, :final message) =>
      'SQLite error $extendedResultCode: $message',
    DriftRemoteException(:final remoteCause) =>
      'Database worker: ${describe(remoteCause)}',
    DriftWrappedException(:final cause?) => 'Database: ${describe(cause)}',
    _ => '${error.runtimeType}: $error',
  };
}

final errorReporterProvider = Provider<ErrorReporter>(
  (ref) => const LoggingErrorReporter(),
);

/// Reports every provider that fails, so no async error is silently dropped.
final class ErrorReportingProviderObserver extends ProviderObserver {
  const ErrorReportingProviderObserver(this._reporter);

  final ErrorReporter _reporter;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final provider = context.provider;
    _reporter.report(
      error,
      stackTrace,
      context: 'provider ${provider.name ?? provider.runtimeType}',
    );
  }
}

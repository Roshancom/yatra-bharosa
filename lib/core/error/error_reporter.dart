import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_failure.dart';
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

/// Logs errors through `dart:developer`, visible in `flutter logs`/DevTools.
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
      error: failure is UnexpectedFailure ? error : failure.cause ?? error,
      stackTrace: stackTrace,
      level: fatal ? 1200 : 1000,
    );
  }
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

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DriftWrappedException;
// The web-safe library that exports it (drift/isolate.dart needs dart:isolate).
// ignore: experimental_member_use
import 'package:drift/remote.dart' show DriftRemoteException;
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:http/http.dart' show ClientException;
// sqlite3/common.dart (not drift/native.dart) so the web build does not pull
// in dart:ffi. It is the same SqliteException class on every platform.
import 'package:sqlite3/common.dart' show SqliteException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_failure.dart';

/// Converts any thrown object into an [AppFailure].
///
/// This is the single place that knows about third-party exception types, so
/// repositories can wrap calls with [ErrorMapper.guard] and the rest of the
/// app only handles [AppFailure].
abstract final class ErrorMapper {
  /// Prefix used by our Postgres RPCs for stable error codes, e.g.
  /// `YB_TRIP_NOT_FOUND: trip does not exist` (API_DESIGN.md §1).
  static const _rpcCodePrefix = 'YB_';

  /// The saved session can no longer be refreshed; only signing in helps.
  static const _endedSessionCodes = {
    'refresh_token_not_found',
    'refresh_token_already_used',
    'session_not_found',
    'session_expired',
    'bad_jwt',
    'no_authorization',
  };

  static AppFailure map(Object error) {
    return switch (error) {
      AppFailure() => error,
      // Riverpod 3 wraps errors thrown while building a provider (including
      // when a dependency failed); classify the original error instead.
      ProviderException(:final exception) => map(exception),
      SocketException() ||
      TimeoutException() ||
      HandshakeException() ||
      ClientException() => NetworkFailure(error.runtimeType.toString(), error),
      AuthRetryableFetchException() => NetworkFailure(
        'Auth request could not reach the server',
        error,
      ),
      AuthSessionMissingException() => SessionExpiredFailure(
        'No auth session',
        error,
      ),
      AuthException(:final statusCode) when statusCode == '401' =>
        SessionExpiredFailure('Auth rejected the session', error),
      AuthException(:final code) when _endedSessionCodes.contains(code) =>
        SessionExpiredFailure('Auth session ended: $code', error),
      AuthException() => _mapAuth(error),
      PostgrestException() => _mapPostgrest(error),
      StorageException(:final statusCode) when statusCode == '403' =>
        PermissionDeniedFailure('Storage access denied', error),
      StorageException(:final statusCode) when statusCode == '404' =>
        NotFoundFailure('Storage object not found', error),
      // DriftRemoteException: the database runs in a background isolate, or
      // in a worker on the web.
      SqliteException() || DriftWrappedException() || DriftRemoteException() =>
        LocalStorageFailure(error.runtimeType.toString(), error),
      _ => UnexpectedFailure(error.runtimeType.toString(), error),
    };
  }

  static AppFailure _mapPostgrest(PostgrestException e) {
    final code = e.code ?? '';
    final rpcCode = e.message.startsWith(_rpcCodePrefix)
        ? e.message.split(':').first.trim()
        : null;

    if (rpcCode != null) {
      if (rpcCode.endsWith('_NOT_FOUND')) {
        return NotFoundFailure(rpcCode, e);
      }
      if (rpcCode.endsWith('_EXISTS') || rpcCode.contains('CONFLICT')) {
        return ConflictFailure(rpcCode, rpcCode, cause: e);
      }
      return ValidationFailure(rpcCode, rpcCode, cause: e);
    }

    return switch (code) {
      '42501' => PermissionDeniedFailure('RLS rejected the request', e),
      'PGRST116' => NotFoundFailure('No matching row', e),
      'PGRST301' || 'PGRST303' => SessionExpiredFailure('JWT rejected', e),
      // Function, table or column missing: migrations not applied.
      'PGRST202' ||
      'PGRST204' ||
      'PGRST205' ||
      '42883' ||
      '42P01' ||
      '42703' => ConfigurationFailure('Server schema: $code', cause: e),
      '23505' => ConflictFailure(code, 'Duplicate key', cause: e),
      '23502' ||
      '23503' ||
      '23514' ||
      '22P02' ||
      '22001' => ValidationFailure(code, 'Constraint violation', cause: e),
      _ => UnexpectedFailure('Postgrest error $code', e),
    };
  }

  /// Runs [action] and rethrows any error as an [AppFailure].
  static Future<T> guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(map(error), stackTrace);
    }
  }

  static AppFailure _mapAuth(AuthException error) {
    final reason = switch (error.code) {
      'invalid_credentials' ||
      'user_not_found' => AuthFailureReason.invalidCredentials,
      'email_not_confirmed' ||
      'phone_not_confirmed' => AuthFailureReason.emailNotVerified,
      'user_already_exists' ||
      'email_exists' ||
      'phone_exists' => AuthFailureReason.accountExists,
      'weak_password' => AuthFailureReason.weakPassword,
      'same_password' => AuthFailureReason.samePassword,
      'otp_expired' ||
      'otp_disabled' ||
      'validation_failed' ||
      'bad_code_verifier' => AuthFailureReason.invalidCode,
      'over_email_send_rate_limit' => AuthFailureReason.emailRateLimited,
      'over_request_rate_limit' ||
      'over_sms_send_rate_limit' => AuthFailureReason.rateLimited,
      'sms_send_failed' ||
      'phone_provider_disabled' ||
      'provider_disabled' => AuthFailureReason.phoneAuthUnavailable,
      'signup_disabled' => AuthFailureReason.signUpDisabled,
      _ => switch (error.message.toLowerCase()) {
        final m when m.contains('invalid login credentials') =>
          AuthFailureReason.invalidCredentials,
        final m when m.contains('email not confirmed') =>
          AuthFailureReason.emailNotVerified,
        final m
            when m.contains('token has expired') ||
                m.contains('token is invalid') =>
          AuthFailureReason.invalidCode,
        final m when m.contains('already registered') =>
          AuthFailureReason.accountExists,
        final m when m.contains('email rate limit') =>
          AuthFailureReason.emailRateLimited,
        final m when m.contains('rate limit') => AuthFailureReason.rateLimited,
        // GoTrue: "Error sending confirmation email" / "... magic link" etc.
        final m when m.contains('error sending') =>
          AuthFailureReason.emailSendFailed,
        _ => AuthFailureReason.other,
      },
    };
    // The message is Supabase's own text; it never contains the password.
    return AuthFailure(
      reason,
      'Auth error: ${error.code ?? error.statusCode}',
      error,
      error.message,
    );
  }
}

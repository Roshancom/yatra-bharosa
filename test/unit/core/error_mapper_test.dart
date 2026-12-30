import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart' show SqliteException;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/error/error_mapper.dart';

void main() {
  group('ErrorMapper.map', () {
    test('network errors become retryable NetworkFailure', () {
      for (final error in [
        const SocketException('offline'),
        TimeoutException('slow'),
        ClientException('reset'),
        AuthRetryableFetchException(),
      ]) {
        final failure = ErrorMapper.map(error);
        expect(failure, isA<NetworkFailure>(), reason: '$error');
        expect(failure.isRetryable, isTrue);
      }
    });

    test('auth session problems become SessionExpiredFailure', () {
      expect(
        ErrorMapper.map(AuthSessionMissingException()),
        isA<SessionExpiredFailure>(),
      );
      expect(
        ErrorMapper.map(const AuthException('expired', statusCode: '401')),
        isA<SessionExpiredFailure>(),
      );
    });

    test('Supabase auth error codes map to AuthFailure reasons', () {
      AuthFailureReason reasonOf(String code, [String message = 'm']) {
        final failure = ErrorMapper.map(
          AuthApiException(message, statusCode: '400', code: code),
        );
        expect(failure, isA<AuthFailure>());
        return (failure as AuthFailure).reason;
      }

      expect(
        reasonOf('invalid_credentials'),
        AuthFailureReason.invalidCredentials,
      );
      expect(
        reasonOf('email_not_confirmed'),
        AuthFailureReason.emailNotVerified,
      );
      expect(reasonOf('user_already_exists'), AuthFailureReason.accountExists);
      expect(reasonOf('email_exists'), AuthFailureReason.accountExists);
      expect(reasonOf('weak_password'), AuthFailureReason.weakPassword);
      expect(reasonOf('same_password'), AuthFailureReason.samePassword);
      expect(reasonOf('otp_expired'), AuthFailureReason.invalidCode);
      expect(
        reasonOf('over_email_send_rate_limit'),
        AuthFailureReason.emailRateLimited,
      );
      expect(
        reasonOf('over_sms_send_rate_limit'),
        AuthFailureReason.rateLimited,
      );
      expect(
        reasonOf('sms_send_failed'),
        AuthFailureReason.phoneAuthUnavailable,
      );
      expect(reasonOf('signup_disabled'), AuthFailureReason.signUpDisabled);
      expect(reasonOf('something_new'), AuthFailureReason.other);
    });

    test('older auth servers are recognised by message text', () {
      AuthFailureReason reasonOf(String message) => (ErrorMapper.map(
        AuthException(message, statusCode: '400'),
      ) as AuthFailure).reason;
      expect(
        reasonOf('Invalid login credentials'),
        AuthFailureReason.invalidCredentials,
      );
      expect(
        reasonOf('Email not confirmed'),
        AuthFailureReason.emailNotVerified,
      );
      expect(
        reasonOf('Token has expired or is invalid'),
        AuthFailureReason.invalidCode,
      );
      expect(
        reasonOf('User already registered'),
        AuthFailureReason.accountExists,
      );
    });

    test('every auth reason has a user message that is safe to show', () {
      for (final reason in AuthFailureReason.values) {
        final message = AuthFailure(reason).userMessage;
        expect(message, isNotEmpty);
        expect(message.toLowerCase(), isNot(contains('exception')));
      }
      // Wrong email and wrong password are indistinguishable to the user.
      expect(
        AuthFailure(AuthFailureReason.invalidCredentials).userMessage,
        contains('email or password'),
      );
    });

    test('Postgres codes map to typed failures', () {
      PostgrestException pg(String code) =>
          PostgrestException(message: 'x', code: code);
      expect(ErrorMapper.map(pg('42501')), isA<PermissionDeniedFailure>());
      expect(ErrorMapper.map(pg('PGRST116')), isA<NotFoundFailure>());
      expect(ErrorMapper.map(pg('PGRST301')), isA<SessionExpiredFailure>());
      expect(ErrorMapper.map(pg('23505')), isA<ConflictFailure>());
      expect(ErrorMapper.map(pg('23514')), isA<ValidationFailure>());
      expect(ErrorMapper.map(pg('XX000')), isA<UnexpectedFailure>());
    });

    test('YB_ RPC codes are parsed from the message', () {
      PostgrestException rpc(String msg) =>
          PostgrestException(message: msg, code: 'P0001');
      expect(
        ErrorMapper.map(rpc('YB_TRIP_NOT_FOUND: no trip')),
        isA<NotFoundFailure>(),
      );
      final conflict = ErrorMapper.map(
        rpc('YB_ACTIVE_TRIP_EXISTS: already active'),
      );
      expect(conflict, isA<ConflictFailure>());
      expect((conflict as ConflictFailure).code, 'YB_ACTIVE_TRIP_EXISTS');
      final validation = ErrorMapper.map(rpc('YB_GUARDIAN_NOT_LINKED: x'));
      expect(validation, isA<ValidationFailure>());
    });

    test('SQLite errors become LocalStorageFailure', () {
      expect(
        ErrorMapper.map(SqliteException(extendedResultCode: 1, message: 'x')),
        isA<LocalStorageFailure>(),
      );
    });

    test('AppFailure passes through unchanged and unknowns are unexpected', () {
      const failure = NotFoundFailure();
      expect(identical(ErrorMapper.map(failure), failure), isTrue);
      expect(ErrorMapper.map(StateError('x')), isA<UnexpectedFailure>());
    });
  });

  test('guard rethrows as AppFailure and keeps successful values', () async {
    expect(await ErrorMapper.guard(() async => 42), 42);
    await expectLater(
      ErrorMapper.guard<void>(() async => throw const SocketException('x')),
      throwsA(isA<NetworkFailure>()),
    );
  });
}

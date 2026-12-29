import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/data/supabase/supabase_auth_repository.dart';
import 'package:yatra_bharosa/features/auth/domain/repositories/auth_repository.dart';

class _MockGoTrue extends Mock implements sb.GoTrueClient {}

sb.User _user({
  String id = 'u1',
  String? email = 'sita@example.com',
  String? phone,
  bool confirmed = true,
}) => sb.User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-22T00:00:00Z',
  email: email,
  phone: phone,
  emailConfirmedAt: confirmed ? '2026-12-22T00:00:00Z' : null,
);

sb.Session _session(sb.User user) =>
    sb.Session(accessToken: 'token', tokenType: 'bearer', user: user);

sb.AuthResponse _response(sb.User user, {bool withSession = true}) =>
    sb.AuthResponse(session: withSession ? _session(user) : null, user: user);

void main() {
  late _MockGoTrue auth;
  late StreamController<sb.AuthState> events;
  late SupabaseAuthRepository repo;

  setUp(() {
    auth = _MockGoTrue();
    events = StreamController<sb.AuthState>.broadcast();
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);
    when(() => auth.currentUser).thenReturn(null);
    repo = SupabaseAuthRepository(auth);
  });

  tearDown(() => events.close());

  group('session restoration', () {
    test('no persisted session means signed out', () {
      expect(repo.currentUser, isNull);
    });

    test('a persisted session is available immediately, without network', () {
      when(() => auth.currentUser)
          .thenReturn(_user(id: 'abc', phone: '9779841000000'));
      final user = repo.currentUser!;
      expect(user.id, 'abc');
      expect(user.email, 'sita@example.com');
      expect(user.phone, '+9779841000000');
      expect(user.isVerified, isTrue);
    });

    test('an unconfirmed account is reported as not verified', () {
      when(() => auth.currentUser).thenReturn(_user(confirmed: false));
      expect(repo.currentUser!.isVerified, isFalse);
    });
  });

  group('authStateChanges', () {
    test('emits sign-in and sign-out, ignoring token refreshes', () async {
      final emitted = <String?>[];
      final sub = repo.authStateChanges().listen((u) => emitted.add(u?.id));
      await Future<void>.delayed(Duration.zero);

      final user = _user();
      events.add(sb.AuthState(sb.AuthChangeEvent.signedIn, _session(user)));
      events.add(
        sb.AuthState(sb.AuthChangeEvent.tokenRefreshed, _session(user)),
      );
      events.add(sb.AuthState(sb.AuthChangeEvent.userUpdated, _session(user)));
      events.add(sb.AuthState(sb.AuthChangeEvent.signedOut, null));
      await Future<void>.delayed(Duration.zero);

      expect(emitted, ['u1', null]);
      await sub.cancel();
    });

    test('does not re-emit the user that was already restored', () async {
      final user = _user();
      when(() => auth.currentUser).thenReturn(user);
      final emitted = <String?>[];
      final sub = repo.authStateChanges().listen((u) => emitted.add(u?.id));
      await Future<void>.delayed(Duration.zero);
      events.add(
        sb.AuthState(sb.AuthChangeEvent.initialSession, _session(user)),
      );
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isEmpty);
      await sub.cancel();
    });
  });

  group('sign up and sign in', () {
    test('sign up without a session asks for email verification', () async {
      when(() => auth.signUp(email: 'sita@example.com', password: 'Passw0rd!'))
          .thenAnswer(
            (_) async => _response(_user(confirmed: false), withSession: false),
          );
      expect(
        await repo.signUpWithEmail(
          email: ' sita@example.com ',
          password: 'Passw0rd!',
        ),
        SignUpOutcome.verificationRequired,
      );
    });

    test('sign up for an already confirmed email says to sign in', () async {
      // Supabase's answer for a repeated sign-up: a user with no identities,
      // no session, and no email sent.
      final placeholder = sb.User(
        id: 'u1',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-12-22T00:00:00Z',
        email: 'sita@example.com',
        identities: const [],
      );
      when(() => auth.signUp(email: 'sita@example.com', password: 'Passw0rd!'))
          .thenAnswer((_) async => _response(placeholder, withSession: false));
      await expectLater(
        repo.signUpWithEmail(email: 'sita@example.com', password: 'Passw0rd!'),
        throwsA(
          isA<AuthFailure>()
              .having(
                (f) => f.reason,
                'reason',
                AuthFailureReason.accountExists,
              )
              .having((f) => f.userMessage, 'message', contains('signing in')),
        ),
      );
    });

    test('a new sign-up with an identity goes to the code screen', () async {
      final user = sb.User(
        id: 'u2',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-12-22T00:00:00Z',
        email: 'new@example.com',
        identities: [
          sb.UserIdentity(
            id: 'u2',
            userId: 'u2',
            identityData: const {},
            identityId: 'i2',
            provider: 'email',
            createdAt: '2026-12-22T00:00:00Z',
            lastSignInAt: '2026-12-22T00:00:00Z',
          ),
        ],
      );
      when(() => auth.signUp(email: 'new@example.com', password: 'Passw0rd!'))
          .thenAnswer((_) async => _response(user, withSession: false));
      expect(
        await repo.signUpWithEmail(
          email: 'new@example.com',
          password: 'Passw0rd!',
        ),
        SignUpOutcome.verificationRequired,
      );
    });

    test('email quota and SMTP failures show Supabase\'s own text', () async {
      when(() => auth.signUp(email: 'a@b.co', password: 'Passw0rd!')).thenThrow(
        const sb.AuthApiException(
          'email rate limit exceeded',
          statusCode: '429',
          code: 'over_email_send_rate_limit',
        ),
      );
      await expectLater(
        repo.signUpWithEmail(email: 'a@b.co', password: 'Passw0rd!'),
        throwsA(
          isA<AuthFailure>()
              .having(
                (f) => f.reason,
                'reason',
                AuthFailureReason.emailRateLimited,
              )
              .having(
                (f) => f.userMessage,
                'message',
                contains('email rate limit exceeded'),
              ),
        ),
      );
      when(() => auth.signUp(email: 'c@d.co', password: 'Passw0rd!')).thenThrow(
        const sb.AuthApiException(
          'Error sending confirmation email',
          statusCode: '500',
          code: 'unexpected_failure',
        ),
      );
      await expectLater(
        repo.signUpWithEmail(email: 'c@d.co', password: 'Passw0rd!'),
        throwsA(
          isA<AuthFailure>()
              .having(
                (f) => f.reason,
                'reason',
                AuthFailureReason.emailSendFailed,
              )
              .having(
                (f) => f.userMessage,
                'message',
                contains('Error sending confirmation email'),
              ),
        ),
      );
    });

    test('sign up that returns a session is signed in', () async {
      when(() => auth.signUp(email: 'a@b.co', password: 'Passw0rd!'))
          .thenAnswer((_) async => _response(_user()));
      expect(
        await repo.signUpWithEmail(email: 'a@b.co', password: 'Passw0rd!'),
        SignUpOutcome.signedIn,
      );
    });

    test('wrong password becomes an invalid-credentials failure', () async {
      when(() => auth.signInWithPassword(email: 'a@b.co', password: 'bad'))
          .thenThrow(
            const sb.AuthApiException(
              'Invalid login credentials',
              statusCode: '400',
              code: 'invalid_credentials',
            ),
          );
      await expectLater(
        repo.signInWithEmail(email: 'a@b.co', password: 'bad'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.reason,
            'reason',
            AuthFailureReason.invalidCredentials,
          ),
        ),
      );
    });

    test(
      'unconfirmed email is reported so the app can ask for the code',
      () async {
        when(() => auth.signInWithPassword(email: 'a@b.co', password: 'x'))
            .thenThrow(
              const sb.AuthApiException(
                'Email not confirmed',
                statusCode: '400',
                code: 'email_not_confirmed',
              ),
            );
        await expectLater(
          repo.signInWithEmail(email: 'a@b.co', password: 'x'),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.reason,
              'reason',
              AuthFailureReason.emailNotVerified,
            ),
          ),
        );
      },
    );

    test('a network error becomes a retryable NetworkFailure', () async {
      when(() => auth.signInWithPassword(email: 'a@b.co', password: 'x'))
          .thenThrow(sb.AuthRetryableFetchException(message: 'offline'));
      await expectLater(
        repo.signInWithEmail(email: 'a@b.co', password: 'x'),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('failure text never contains the password', () async {
      when(
        () => auth.signInWithPassword(email: 'a@b.co', password: 'Secret123'),
      ).thenThrow(
        const sb.AuthApiException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      );
      try {
        await repo.signInWithEmail(email: 'a@b.co', password: 'Secret123');
        fail('expected a failure');
      } on AuthFailure catch (failure) {
        expect(failure.message, isNot(contains('Secret123')));
        expect(failure.userMessage, isNot(contains('Secret123')));
      }
    });
  });

  group('codes', () {
    test('verifyEmail uses the signup code type', () async {
      when(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: sb.OtpType.signup,
        ),
      ).thenAnswer((_) async => _response(_user()));
      await repo.verifyEmail(email: 'a@b.co', code: ' 123456 ');
      verify(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: sb.OtpType.signup,
        ),
      ).called(1);
    });

    test('an expired code maps to invalid-code', () async {
      when(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '000000',
          type: sb.OtpType.signup,
        ),
      ).thenThrow(
        const sb.AuthApiException(
          'Token has expired or is invalid',
          statusCode: '403',
          code: 'otp_expired',
        ),
      );
      await expectLater(
        repo.verifyEmail(email: 'a@b.co', code: '000000'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.reason,
            'reason',
            AuthFailureReason.invalidCode,
          ),
        ),
      );
    });

    test('resend uses the signup type', () async {
      when(() => auth.resend(type: sb.OtpType.signup, email: 'a@b.co'))
          .thenAnswer((_) async => sb.ResendResponse());
      await repo.resendVerificationEmail('a@b.co');
      verify(() => auth.resend(type: sb.OtpType.signup, email: 'a@b.co'))
          .called(1);
    });

    test('phone OTP request and verification', () async {
      when(
        () =>
            auth.signInWithOtp(phone: '+9779841000000', shouldCreateUser: true),
      ).thenAnswer((_) async {});
      when(
        () => auth.verifyOTP(
          phone: '+9779841000000',
          token: '654321',
          type: sb.OtpType.sms,
        ),
      ).thenAnswer(
        (_) async => _response(_user(email: null, phone: '9779841000000')),
      );
      await repo.requestPhoneOtp('+9779841000000');
      await repo.verifyPhoneOtp(phoneE164: '+9779841000000', code: '654321');
    });

    test(
      'SMS provider problems are reported as phone sign-in unavailable',
      () async {
        when(
          () => auth.signInWithOtp(
            phone: any(named: 'phone'),
            shouldCreateUser: true,
          ),
        ).thenThrow(
          const sb.AuthApiException(
            'sms provider disabled',
            statusCode: '400',
            code: 'sms_send_failed',
          ),
        );
        await expectLater(
          repo.requestPhoneOtp('+9779841000000'),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.reason,
              'reason',
              AuthFailureReason.phoneAuthUnavailable,
            ),
          ),
        );
      },
    );
  });

  group('password reset', () {
    setUp(() {
      registerFallbackValue(sb.UserAttributes());
    });

    test('verifies the recovery code then sets the new password', () async {
      when(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: sb.OtpType.recovery,
        ),
      ).thenAnswer((_) async => _response(_user()));
      when(() => auth.updateUser(any()))
          .thenAnswer((_) async => sb.UserResponse.fromJson(_user().toJson()));
      await repo.resetPassword(
        email: 'a@b.co',
        code: '123456',
        newPassword: 'NewPassw0rd',
      );
      final attrs =
          verify(() => auth.updateUser(captureAny())).captured.single
              as sb.UserAttributes;
      expect(attrs.password, 'NewPassw0rd');
    });

    test('holds back auth events until the reset finishes', () async {
      final emitted = <String?>[];
      final sub = repo.authStateChanges().listen((u) => emitted.add(u?.id));
      final gate = Completer<void>();
      when(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: sb.OtpType.recovery,
        ),
      ).thenAnswer((_) async {
        events.add(
          sb.AuthState(sb.AuthChangeEvent.signedIn, _session(_user())),
        );
        return _response(_user());
      });
      when(() => auth.updateUser(any())).thenAnswer((_) async {
        await gate.future;
        return sb.UserResponse.fromJson(_user().toJson());
      });
      final done = repo.resetPassword(
        email: 'a@b.co',
        code: '123456',
        newPassword: 'NewPassw0rd',
      );
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isEmpty, reason: 'no sign-in event while resetting');
      gate.complete();
      await done;
      await sub.cancel();
    });

    test('signs out again if the new password is refused', () async {
      when(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: sb.OtpType.recovery,
        ),
      ).thenAnswer((_) async => _response(_user()));
      when(() => auth.updateUser(any())).thenThrow(
        const sb.AuthApiException(
          'weak',
          statusCode: '422',
          code: 'weak_password',
        ),
      );
      when(() => auth.signOut()).thenAnswer((_) async {});
      await expectLater(
        repo.resetPassword(email: 'a@b.co', code: '123456', newPassword: 'abc'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.reason,
            'reason',
            AuthFailureReason.weakPassword,
          ),
        ),
      );
      verify(() => auth.signOut()).called(1);
    });

    test('requesting a reset code calls resetPasswordForEmail', () async {
      when(() => auth.resetPasswordForEmail('a@b.co')).thenAnswer((_) async {});
      await repo.sendPasswordResetCode(' a@b.co ');
      verify(() => auth.resetPasswordForEmail('a@b.co')).called(1);
    });
  });

  group('sign out', () {
    test('signs out locally', () async {
      when(() => auth.signOut()).thenAnswer((_) async {});
      await repo.signOut();
      verify(() => auth.signOut()).called(1);
    });

    test(
      'offline sign-out still succeeds once the local session is gone',
      () async {
        when(() => auth.signOut())
            .thenThrow(sb.AuthRetryableFetchException(message: 'offline'));
        // currentUser stays null (session already removed locally).
        await repo.signOut();
      },
    );

    test(
      'offline sign-out fails if the session is somehow still there',
      () async {
        when(() => auth.currentUser).thenReturn(_user());
        when(() => auth.signOut())
            .thenThrow(sb.AuthRetryableFetchException(message: 'offline'));
        await expectLater(repo.signOut(), throwsA(isA<NetworkFailure>()));
      },
    );
  });
}

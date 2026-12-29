import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/validation/auth_validators.dart';

/// [AuthRepository] over Supabase Auth.
///
/// Email verification and password reset use the one-time code that Supabase
/// emails (`{{ .Token }}` in the email templates, see supabase/README.md), so
/// no deep links are needed. Sessions are persisted and refreshed by the
/// Supabase client; see `SecureSessionStorage`.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth);

  final sb.GoTrueClient _auth;

  /// While a password reset is half-done the user holds a valid session but
  /// has not finished the flow; auth events are held back until it ends.
  bool _resetInProgress = false;

  @override
  AuthUser? get currentUser => _toUser(_auth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() {
    // A plain controller (not `async*`) so cancelling stops listening at once.
    late final StreamController<AuthUser?> controller;
    StreamSubscription<sb.AuthState>? subscription;
    controller = StreamController<AuthUser?>(
      onListen: () {
        var lastId = _auth.currentUser?.id;
        var lastVerified = _toUser(_auth.currentUser)?.isVerified;
        subscription = _auth.onAuthStateChange.listen((state) {
          if (_resetInProgress) return;
          final user = _toUser(state.session?.user);
          // Token refreshes and profile updates keep the same account: skip.
          if (user?.id == lastId && user?.isVerified == lastVerified) return;
          lastId = user?.id;
          lastVerified = user?.isVerified;
          controller.add(user);
        }, onError: controller.addError);
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
  }) => ErrorMapper.guard(() async {
    final response = await _auth.signUp(
      email: email.trim(),
      password: password,
    );
    // With "Confirm email" on, Supabase answers a sign-up for an already
    // confirmed address with a placeholder user that has no identities and
    // sends no email (auth log: user_repeated_signup). Say so instead of
    // waiting on a code that will never arrive.
    final identities = response.user?.identities;
    if (response.session == null && identities != null && identities.isEmpty) {
      throw const AuthFailure(
        AuthFailureReason.accountExists,
        'signUp returned an existing account (no identities)',
      );
    }
    return response.session == null
        ? SignUpOutcome.verificationRequired
        : SignUpOutcome.signedIn;
  });

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) => ErrorMapper.guard(() async {
    await _auth.signInWithPassword(email: email.trim(), password: password);
  });

  @override
  Future<void> verifyEmail({required String email, required String code}) =>
      ErrorMapper.guard(() async {
        await _auth.verifyOTP(
          email: email.trim(),
          token: AuthValidators.normalizeCode(code),
          type: sb.OtpType.signup,
        );
      });

  @override
  Future<void> resendVerificationEmail(String email) =>
      ErrorMapper.guard(() async {
        await _auth.resend(type: sb.OtpType.signup, email: email.trim());
      });

  @override
  Future<void> sendPasswordResetCode(String email) =>
      ErrorMapper.guard(() => _auth.resetPasswordForEmail(email.trim()));

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _resetInProgress = true;
    try {
      await ErrorMapper.guard(() async {
        await _auth.verifyOTP(
          email: email.trim(),
          token: code.trim(),
          type: sb.OtpType.recovery,
        );
        try {
          await _auth.updateUser(sb.UserAttributes(password: newPassword));
        } catch (_) {
          // Do not leave a recovery session open if the password was refused.
          await _auth.signOut();
          rethrow;
        }
      });
    } finally {
      _resetInProgress = false;
    }
  }

  @override
  Future<void> requestPhoneOtp(String phoneE164) => ErrorMapper.guard(
    () => _auth.signInWithOtp(phone: phoneE164, shouldCreateUser: true),
  );

  @override
  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String code,
  }) => ErrorMapper.guard(() async {
    await _auth.verifyOTP(
      phone: phoneE164,
      token: code.trim(),
      type: sb.OtpType.sms,
    );
  });

  @override
  Future<void> signOut() async {
    try {
      await ErrorMapper.guard(() => _auth.signOut());
    } on NetworkFailure {
      // The local session is removed before the server is told; being offline
      // only means the refresh token is not revoked remotely.
      if (_auth.currentUser != null) rethrow;
    }
  }

  static AuthUser? _toUser(sb.User? user) {
    if (user == null) return null;
    final phone = user.phone;
    return AuthUser(
      id: user.id,
      email: user.email,
      phone: (phone == null || phone.isEmpty) ? null : '+$phone',
      isVerified:
          user.emailConfirmedAt != null || user.phoneConfirmedAt != null,
    );
  }
}

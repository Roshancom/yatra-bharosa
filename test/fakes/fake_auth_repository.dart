import 'dart:async';

import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/domain/entities/auth_user.dart';
import 'package:yatra_bharosa/features/auth/domain/repositories/auth_repository.dart';

/// In-memory stand-in for Supabase Auth, used by tests only. Behaves like the
/// real service: accounts need an emailed code before they can sign in, wrong
/// passwords and codes are rejected, and the session survives while the same
/// instance is reused (a simulated app restart).
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.requireEmailVerification = true});

  static const validCode = '123456';

  final bool requireEmailVerification;
  final _accounts = <String, _Account>{};
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;

  /// When true every network call throws [NetworkFailure].
  bool networkDown = false;
  int signUpCalls = 0;
  int resendCalls = 0;
  final resetCodesSentTo = <String>[];

  /// Seeds a confirmed account and signs it in (as if from a previous run).
  AuthUser seedSignedIn({
    String email = 'sita@example.com',
    String password = 'Passw0rd!',
    String? phone,
    bool verified = true,
  }) {
    final account = _Account(
      email,
      password,
      id: 'user-${_accounts.length + 1}',
    )..verified = verified;
    _accounts[email] = account;
    return _current = account.toUser(phone: phone);
  }

  void seedAccount(String email, String password, {bool verified = true}) {
    _accounts[email] = _Account(
      email,
      password,
      id: 'user-${_accounts.length + 1}',
    )..verified = verified;
  }

  void _checkNetwork() {
    if (networkDown) throw const NetworkFailure();
  }

  void _setCurrent(AuthUser? user) {
    _current = user;
    _controller.add(user);
  }

  @override
  AuthUser? get currentUser => _current;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    _checkNetwork();
    signUpCalls++;
    final key = email.trim();
    if (_accounts[key]?.verified ?? false) {
      throw const AuthFailure(AuthFailureReason.accountExists);
    }
    final account = _Account(key, password, id: 'user-${_accounts.length + 1}')
      ..verified = !requireEmailVerification;
    _accounts[key] = account;
    if (requireEmailVerification) return SignUpOutcome.verificationRequired;
    _setCurrent(account.toUser());
    return SignUpOutcome.signedIn;
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _checkNetwork();
    final account = _accounts[email.trim()];
    if (account == null || account.password != password) {
      throw const AuthFailure(AuthFailureReason.invalidCredentials);
    }
    if (!account.verified) {
      throw const AuthFailure(AuthFailureReason.emailNotVerified);
    }
    _setCurrent(account.toUser());
  }

  @override
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    _checkNetwork();
    final account = _accounts[email.trim()];
    if (account == null || code != validCode) {
      throw const AuthFailure(AuthFailureReason.invalidCode);
    }
    account.verified = true;
    _setCurrent(account.toUser());
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    _checkNetwork();
    resendCalls++;
  }

  @override
  Future<void> sendPasswordResetCode(String email) async {
    _checkNetwork();
    // Like Supabase: no error whether or not the account exists.
    resetCodesSentTo.add(email.trim());
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _checkNetwork();
    final account = _accounts[email.trim()];
    if (account == null || code != validCode) {
      throw const AuthFailure(AuthFailureReason.invalidCode);
    }
    if (newPassword == account.password) {
      throw const AuthFailure(AuthFailureReason.samePassword);
    }
    account.password = newPassword;
    account.verified = true;
    _setCurrent(account.toUser());
  }

  @override
  Future<void> requestPhoneOtp(String phoneE164) async {
    _checkNetwork();
    phoneCodesSentTo.add(phoneE164);
  }

  final phoneCodesSentTo = <String>[];

  @override
  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String code,
  }) async {
    _checkNetwork();
    if (code != validCode) {
      throw const AuthFailure(AuthFailureReason.invalidCode);
    }
    _setCurrent(
      AuthUser(id: 'phone-$phoneE164', phone: phoneE164, isVerified: true),
    );
  }

  @override
  Future<void> signOut() async {
    _setCurrent(null);
  }

  /// Simulates the server ending the session (revoked, deleted account).
  void expireSession() => _setCurrent(null);
}

class _Account {
  _Account(this.email, this.password, {required this.id});

  final String email;
  final String id;
  String password;
  bool verified = false;

  AuthUser toUser({String? phone}) =>
      AuthUser(id: id, email: email, phone: phone, isVerified: verified);
}

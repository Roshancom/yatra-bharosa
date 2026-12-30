import '../entities/auth_user.dart';

/// Result of creating an account.
enum SignUpOutcome {
  /// A code was emailed; the account is usable once it is entered.
  verificationRequired,

  /// The project does not require email confirmation and the user is signed in.
  signedIn,
}

/// Account and session operations. Implemented over Supabase Auth; every
/// failure is thrown as an `AppFailure`.
abstract interface class AuthRepository {
  /// The account restored from the persisted session, or null when signed out.
  /// Available immediately after startup, without network access.
  AuthUser? get currentUser;

  /// Emits each time the signed-in account changes (sign-in, sign-out,
  /// session lost). Token refreshes do not emit.
  Stream<AuthUser?> authStateChanges();

  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
  });

  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  /// Confirms the address with the code from the verification email.
  Future<void> verifyEmail({required String email, required String code});

  Future<void> resendVerificationEmail(String email);

  /// Emails a password-reset code. Succeeds whether or not the address has an
  /// account, so it cannot be used to discover who is registered.
  Future<void> sendPasswordResetCode(String email);

  /// Verifies [code], sets [newPassword] and leaves the user signed in. If
  /// the password is rejected the user is signed out again.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Sends an SMS code. Only offered when phone auth is configured.
  Future<void> requestPhoneOtp(String phoneE164);

  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String code,
  });

  Future<void> signOut();
}

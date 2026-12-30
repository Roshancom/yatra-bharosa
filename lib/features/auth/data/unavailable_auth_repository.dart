import '../../../core/error/app_failure.dart';
import '../domain/entities/auth_user.dart';
import '../domain/repositories/auth_repository.dart';

/// Used when the build has no Supabase configuration: nobody can sign in, and
/// every attempt explains why. This is not a bypass; it never grants access.
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository();

  static const _failure = ConfigurationFailure(
    'Supabase is not configured: set SUPABASE_URL and '
    'SUPABASE_PUBLISHABLE_KEY in env/<flavour>.json',
  );

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> authStateChanges() => const Stream.empty();

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
  }) => Future.error(_failure);

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) => Future.error(_failure);

  @override
  Future<void> verifyEmail({required String email, required String code}) =>
      Future.error(_failure);

  @override
  Future<void> resendVerificationEmail(String email) => Future.error(_failure);

  @override
  Future<void> sendPasswordResetCode(String email) => Future.error(_failure);

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => Future.error(_failure);

  @override
  Future<void> requestPhoneOtp(String phoneE164) => Future.error(_failure);

  @override
  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String code,
  }) => Future.error(_failure);

  @override
  Future<void> signOut() async {}
}

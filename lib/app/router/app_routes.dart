/// Route paths. Use these instead of string literals in `context.go(...)`.
abstract final class AppRoutes {
  static const splash = '/splash';

  static const welcome = '/welcome';
  static const login = '/login';
  static const loginPhone = '/login/phone';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';

  /// Create profile after sign-up, and edit profile afterwards.
  static const createProfile = '/create-profile';

  static const yatri = '/yatri';
  static const yatriLive = '/yatri/live';
  static const yatriTrips = '/yatri/trips';
  static String yatriTripDetail(String tripId) => '/yatri/trips/$tripId';
  static const yatriProfile = '/yatri/profile';

  static const abhibhavak = '/abhibhavak';
  static const abhibhavakHistory = '/abhibhavak/history';
  static const abhibhavakProfile = '/abhibhavak/profile';

  /// Live view of a trip shared with the signed-in guardian.
  static String abhibhavakMap(String tripId) =>
      '/abhibhavak/map/${Uri.encodeComponent(tripId)}';

  /// Family links and invite codes (both modes).
  static const family = '/family';

  /// `/verify-email?email=...`
  static String verifyEmailFor(String email) =>
      Uri(path: verifyEmail, queryParameters: {'email': email}).toString();

  /// The email from a `?email=` query value, without anything a redirect
  /// appended to it. Supabase adds `?code=...` to a confirmation link's
  /// redirect URL; on the web (hash routing) that lands inside the email
  /// value, e.g. `a@b.com?code=abc`. An email never contains `?`, `#`, `&`.
  static String emailFromQuery(String? value) =>
      (value ?? '').split(RegExp(r'[?#&]')).first.trim();

  /// `/reset-password?email=...`
  static String resetPasswordFor(String email) =>
      Uri(path: resetPassword, queryParameters: {'email': email}).toString();

  /// Reachable while signed out. Everything else needs a verified account and
  /// a profile (enforced by the router redirect).
  static const publicRoutes = {
    welcome,
    login,
    loginPhone,
    register,
    verifyEmail,
    forgotPassword,
    resetPassword,
  };
}

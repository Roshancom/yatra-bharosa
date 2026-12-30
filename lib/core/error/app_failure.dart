/// Typed failures shared by every layer.
///
/// Data-layer code converts low-level exceptions (Supabase, HTTP, SQLite, ...)
/// into an [AppFailure] via `ErrorMapper`. Presentation code only ever deals
/// with [AppFailure]s and shows [userMessage]; [message] and [cause] are for
/// logs. Never put personal data (phone numbers, coordinates) in [message].
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});

  /// Developer-facing description, safe to log.
  final String message;

  /// The original error, if any.
  final Object? cause;

  /// Short, actionable text that can be shown to the user.
  String get userMessage;

  /// Whether retrying the same operation later may succeed.
  bool get isRetryable => false;

  @override
  String toString() => '$runtimeType: $message';
}

/// The device could not reach the server (offline, DNS, timeout, TLS).
final class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'Network unavailable', Object? cause])
    : super(cause: cause);

  @override
  String get userMessage =>
      'Could not reach the server. Check your connection and try again.';

  @override
  bool get isRetryable => true;
}

/// The auth session is missing, expired or could not be refreshed.
final class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure([
    super.message = 'Session expired',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get userMessage => 'Your session has expired. Please sign in again.';
}

/// Why an authentication request was rejected.
enum AuthFailureReason {
  invalidCredentials,
  emailNotVerified,
  accountExists,
  weakPassword,
  samePassword,
  invalidCode,
  rateLimited,

  /// Supabase's per-project email quota is used up (built-in sender: a few
  /// emails per hour). Different from [rateLimited]: waiting a minute is
  /// not enough.
  emailRateLimited,

  /// Supabase could not send the email (e.g. the SMTP server refused it).
  emailSendFailed,
  phoneAuthUnavailable,
  signUpDisabled,
  other,
}

/// A sign-in, sign-up, verification or password request was refused.
///
/// Messages are deliberately generic where specifics would help an attacker
/// (for example "wrong email or password" never says which one is wrong).
final class AuthFailure extends AppFailure {
  const AuthFailure(
    this.reason, [
    super.message = 'Auth request failed',
    Object? cause,
    this.serverMessage,
  ]) : super(cause: cause);

  final AuthFailureReason reason;

  /// Supabase's own error text, shown where the generic message would hide
  /// the real cause (email delivery problems, unrecognised errors). Never
  /// used for credential errors, so it cannot reveal which part was wrong.
  final String? serverMessage;

  String get _serverDetail {
    final text = serverMessage?.trim() ?? '';
    return text.isEmpty ? '' : ' (Supabase: $text)';
  }

  @override
  String get userMessage => switch (reason) {
    AuthFailureReason.invalidCredentials =>
      'Incorrect email or password. Please try again.',
    AuthFailureReason.emailNotVerified =>
      'Please verify your email address first.',
    AuthFailureReason.accountExists =>
      'An account with this email already exists. Try signing in.',
    AuthFailureReason.weakPassword =>
      'Choose a stronger password (at least 8 characters).',
    AuthFailureReason.samePassword =>
      'Choose a password you have not used before.',
    AuthFailureReason.invalidCode =>
      'That code is incorrect or has expired. Request a new one.',
    AuthFailureReason.rateLimited =>
      'Too many attempts. Please wait a minute and try again.',
    AuthFailureReason.emailRateLimited =>
      'The email limit has been reached, so no code was sent. '
          'Try again later.$_serverDetail',
    AuthFailureReason.emailSendFailed =>
      'The verification email could not be sent. '
          'Try again later.$_serverDetail',
    AuthFailureReason.phoneAuthUnavailable =>
      'Phone sign-in is not available right now. Use your email instead.',
    AuthFailureReason.signUpDisabled =>
      'New accounts cannot be created right now.',
    AuthFailureReason.other =>
      'Could not complete that. Please try again.$_serverDetail',
  };

  @override
  bool get isRetryable => reason == AuthFailureReason.rateLimited;
}

/// Why location cannot be used right now.
enum LocationAccessProblem {
  /// The phone's location (GPS) setting is switched off.
  serviceDisabled,

  /// The user has not allowed location for the app (can be asked again).
  denied,

  /// Location was refused permanently; only the settings screen can fix it.
  deniedForever,

  /// Only approximate location was allowed (Android 12+); a route needs
  /// precise location.
  approximateOnly,
}

/// Location is unavailable, so a trip cannot be recorded.
final class LocationAccessFailure extends AppFailure {
  const LocationAccessFailure(
    this.problem, [
    super.message = 'Location unavailable',
  ]);

  final LocationAccessProblem problem;

  @override
  String get userMessage => switch (problem) {
    LocationAccessProblem.serviceDisabled =>
      'Location is turned off. Turn it on to record your trip.',
    LocationAccessProblem.denied =>
      'Allow location access so Yatra Bharosa can record your trip.',
    LocationAccessProblem.deniedForever =>
      'Location access is blocked. Allow it in the app settings to record '
          'your trip.',
    LocationAccessProblem.approximateOnly =>
      'Precise location is off. Turn on "Use precise location" for Yatra '
          'Bharosa to record your route.',
  };
}

/// GPS recording could not be started on this device or browser.
final class TrackingFailure extends AppFailure {
  const TrackingFailure([
    super.message = 'Recording did not start',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get userMessage =>
      'Location recording could not be started. Please try again.';
}

/// Row Level Security or an ownership check rejected the request.
final class PermissionDeniedFailure extends AppFailure {
  const PermissionDeniedFailure([
    super.message = 'Permission denied',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get userMessage => 'You do not have access to this information.';
}

/// The requested record does not exist or is not visible to this user.
final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([super.message = 'Not found', Object? cause])
    : super(cause: cause);

  @override
  String get userMessage => 'We could not find what you were looking for.';
}

/// The request conflicts with existing data (duplicate, already active, ...).
final class ConflictFailure extends AppFailure {
  const ConflictFailure(this.code, super.message, {super.cause});

  /// Stable code such as `23505` or `YB_ACTIVE_TRIP_EXISTS`.
  final String code;

  @override
  String get userMessage => switch (code) {
    activeTripExists =>
      'You already have a trip in progress. End it before starting another.',
    _ => 'This conflicts with information already saved.',
  };

  /// A new trip was started while another is still recording or paused.
  static const activeTripExists = 'YB_ACTIVE_TRIP_EXISTS';
}

/// Input was rejected by validation on the device or the server.
final class ValidationFailure extends AppFailure {
  const ValidationFailure(this.code, super.message, {super.cause});

  final String code;

  @override
  String get userMessage => switch (code) {
    'YB_NOT_FAMILY' =>
      'One of the people you chose is no longer in your family list.',
    'YB_TRIP_ENDED' => 'This trip has ended and can no longer be shared.',
    'YB_TOO_MANY_INVITES' =>
      'You have 10 open invites. Cancel one before creating another.',
    'YB_INVALID_LABEL' => 'Enter a name of 1 to 60 characters.',
    'YB_INVALID_RELATION' => 'Enter a relation of 1 to 40 characters.',
    'YB_INVALID_GUARDIANS' => 'Choose between 1 and 20 family members.',
    'YB_PROFILE_REQUIRED' => 'Create your profile first.',
    _ => 'Some information is not valid. Please check it.',
  };
}

/// Reading or writing the on-device database failed.
final class LocalStorageFailure extends AppFailure {
  const LocalStorageFailure([
    super.message = 'Local storage error',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get userMessage => 'Could not save data on this phone.';
}

/// The build is missing or has invalid environment configuration.
final class ConfigurationFailure extends AppFailure {
  const ConfigurationFailure(super.message, {super.cause});

  @override
  String get userMessage => 'The app is not configured correctly.';
}

/// The feature has no production implementation in this build yet.
final class FeatureUnavailableFailure extends AppFailure {
  const FeatureUnavailableFailure(super.message);

  @override
  String get userMessage => 'This feature is not available yet.';
}

/// Anything not classified above. Always reported to the error reporter.
final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure([super.message = 'Unexpected error', Object? cause])
    : super(cause: cause);

  @override
  String get userMessage => 'Something went wrong. Please try again.';
}

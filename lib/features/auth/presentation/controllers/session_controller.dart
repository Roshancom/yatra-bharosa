import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/error_reporter.dart';
import '../../auth_di.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/user_profile.dart';

/// Who is using the app, as far as routing and screens are concerned.
sealed class SessionState {
  const SessionState();
}

/// Nobody is signed in.
final class SignedOut extends SessionState {
  const SignedOut();
}

/// Signed in, but the email address has not been confirmed with a code yet.
final class NeedsVerification extends SessionState {
  const NeedsVerification(this.user);
  final AuthUser user;
}

/// Signed in and verified, but no profile exists yet.
final class NeedsProfile extends SessionState {
  const NeedsProfile(this.user);
  final AuthUser user;
}

/// Signed in with a profile: the app's protected area is open.
final class SignedIn extends SessionState {
  const SignedIn(this.user, this.profile);
  final AuthUser user;
  final UserProfile profile;
}

/// Restores the session on startup, follows sign-in/sign-out, and loads the
/// profile. While it is loading (or failed with nothing cached) the router
/// shows the splash screen, so no protected screen is ever built without a
/// verified user and profile.
class SessionNotifier extends AsyncNotifier<SessionState> {
  StreamSubscription<AuthUser?>? _subscription;

  @override
  Future<SessionState> build() async {
    final auth = ref.watch(authRepositoryProvider);
    unawaited(_subscription?.cancel());
    _subscription = auth.authStateChanges().listen(
      (user) => unawaited(_resolve(user)),
      onError: (Object error, StackTrace stack) =>
          ref.read(errorReporterProvider).report(ErrorMapper.map(error), stack),
    );
    ref.onDispose(() => unawaited(_subscription?.cancel()));
    return _load(auth.currentUser);
  }

  Future<SessionState> _load(AuthUser? user) async {
    if (user == null) return const SignedOut();
    if (!user.isVerified) return NeedsVerification(user);
    final profile = await ref
        .read(profileRepositoryProvider)
        .fetchMyProfile(user.id);
    return profile == null ? NeedsProfile(user) : SignedIn(user, profile);
  }

  Future<void> _resolve(AuthUser? user) async {
    if (!ref.mounted) return;
    state = const AsyncLoading();
    final next = await AsyncValue.guard(() => _load(user));
    if (!ref.mounted) return;
    state = next;
    if (next case AsyncError(:final error, :final stackTrace)) {
      ref
          .read(errorReporterProvider)
          .report(ErrorMapper.map(error), stackTrace);
    }
  }

  /// Re-reads the current account and profile (retry after a failure, or after
  /// a flow that held back auth events).
  Future<void> refresh() =>
      _resolve(ref.read(authRepositoryProvider).currentUser);

  /// Creates the profile for the signed-in user, or updates the existing one.
  Future<void> saveProfile(ProfileDraft draft) async {
    final current = state.value;
    final profiles = ref.read(profileRepositoryProvider);
    switch (current) {
      case NeedsProfile(:final user):
        final profile = await profiles.createProfile(user.id, draft);
        state = AsyncData(SignedIn(user, profile));
      case SignedIn(:final user):
        final profile = await profiles.updateProfile(user.id, draft);
        state = AsyncData(SignedIn(user, profile));
      default:
        throw StateError('saveProfile called without a verified session');
    }
  }

  /// Takes over a profile that was changed on the server in the background.
  void profileChanged(UserProfile profile) {
    if (state.value case SignedIn(:final user) when user.id == profile.id) {
      state = AsyncData(SignedIn(user, profile));
    }
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    try {
      await ref.read(profileRepositoryProvider).clearLocal();
    } on Object {
      // The cache is keyed to the user id and ignored for anyone else.
    }
    if (ref.mounted) state = const AsyncData(SignedOut());
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// The signed-in user's profile, or null when signed out / no profile yet.
final userProfileProvider = Provider<UserProfile?>((ref) {
  return switch (ref.watch(sessionProvider).value) {
    SignedIn(:final profile) => profile,
    _ => null,
  };
});

/// The signed-in account (email/phone), or null.
final authUserProvider = Provider<AuthUser?>((ref) {
  return switch (ref.watch(sessionProvider).value) {
    NeedsVerification(:final user) ||
    NeedsProfile(:final user) ||
    SignedIn(:final user) => user,
    _ => null,
  };
});

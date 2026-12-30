import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_env.dart';
import '../../core/domain/app_mode.dart';
import '../../features/auth/presentation/controllers/session_controller.dart';
import '../../features/auth/presentation/screens/create_profile_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/phone_login_screen.dart';
import '../../features/auth/presentation/screens/profile_tab_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/settings/presentation/app_mode_controller.dart';
import '../../features/trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../features/following/presentation/screens/abhibhavak_history_screen.dart';
import '../../features/family/presentation/screens/family_screen.dart';
import '../../features/family/presentation/screens/shared_trip_screen.dart';
import '../../features/family/presentation/screens/shared_trips_screen.dart';
import '../../features/trips/presentation/screens/trip_detail_screen.dart';
import '../../features/trips/presentation/screens/yatri_live_trip_screen.dart';
import '../../features/trips/presentation/screens/yatri_start_travel_screen.dart';
import '../../features/trips/presentation/screens/yatri_trips_screen.dart';
import '../app_shell.dart';
import 'app_routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Where the router should send [session] from [location], or null to stay.
///
/// This is the single place that protects routes:
///   * session still loading / failed  -> splash
///   * signed out                      -> public routes only
///   * signed in, email not verified   -> verify-email
///   * verified, no profile            -> create-profile
///   * verified with profile           -> everything except the public routes
@visibleForTesting
String? authRedirect({
  required AsyncValue<SessionState> session,
  required String location,
  required String Function() home,
}) {
  final state = session.value;
  if (state == null) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }
  switch (state) {
    case SignedOut():
      return AppRoutes.publicRoutes.contains(location)
          ? null
          : AppRoutes.welcome;
    case NeedsVerification(:final user):
      return location == AppRoutes.verifyEmail
          ? null
          : AppRoutes.verifyEmailFor(user.email ?? '');
    case NeedsProfile():
      return location == AppRoutes.createProfile
          ? null
          : AppRoutes.createProfile;
    case SignedIn():
      final isEntryRoute =
          AppRoutes.publicRoutes.contains(location) ||
          location == AppRoutes.splash;
      return isEntryRoute ? home() : null;
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen(sessionProvider, (_, _) {
    refreshNotifier.refresh();
  });

  String home() {
    if (ref.read(appModeProvider) == AppMode.abhibhavak) {
      return AppRoutes.abhibhavak;
    }
    return ref.read(currentTripProvider).value != null
        ? AppRoutes.yatriLive
        : AppRoutes.yatri;
  }

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) => authRedirect(
      session: ref.read(sessionProvider),
      location: state.matchedLocation,
      home: home,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.createProfile,
        builder: (context, state) => const CreateProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.loginPhone,
        redirect: (context, state) =>
            ref.read(appEnvProvider).phoneAuthEnabled ? null : AppRoutes.login,
        builder: (context, state) => const PhoneLoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => VerifyEmailScreen(
          email: AppRoutes.emailFromQuery(state.uri.queryParameters['email']),
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => ResetPasswordScreen(
          email: AppRoutes.emailFromQuery(state.uri.queryParameters['email']),
        ),
      ),
      GoRoute(
        path: AppRoutes.family,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const FamilyScreen(),
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return AppShell(currentLocation: state.matchedLocation, child: child);
        },
        routes: [
          GoRoute(
            path: AppRoutes.yatri,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: YatriStartTravelScreen()),
            routes: [
              GoRoute(
                path: 'live',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: YatriLiveTripScreen()),
              ),
              GoRoute(
                path: 'trips',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: YatriTripsScreen()),
                routes: [
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, state) => NoTransitionPage(
                      child: TripDetailScreen(
                        tripId: state.pathParameters['id']!,
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'profile',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProfileTabScreen()),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.abhibhavak,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SharedTripsScreen()),
            routes: [
              GoRoute(
                path: 'map/:id',
                pageBuilder: (context, state) => NoTransitionPage(
                  child: SharedTripScreen(tripId: state.pathParameters['id']!),
                ),
              ),
              GoRoute(
                path: 'history',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: AbhibhavakHistoryScreen()),
              ),
              GoRoute(
                path: 'profile',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProfileTabScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

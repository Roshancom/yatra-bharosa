import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_providers.dart';
import '../../features/abhibhavak/abhibhavak_following_screen.dart';
import '../../features/abhibhavak/abhibhavak_history_screen.dart';
import '../../features/abhibhavak/abhibhavak_map_screen.dart';
import '../../features/auth/create_profile_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_tab_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/yatri/yatri_live_trip_screen.dart';
import '../../features/yatri/yatri_start_travel_screen.dart';
import '../../features/yatri/yatri_trips_screen.dart';
import '../widgets/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen(userProfileProvider, (_, _) {
    refreshNotifier.refresh();
  });

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/welcome',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final hasProfile = ref.read(userProfileProvider) != null;
      final loc = state.matchedLocation;
      final isAuthRoute =
          loc == '/welcome' || loc == '/create-profile' || loc == '/login';
      if (!hasProfile && !isAuthRoute) {
        return '/welcome';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/create-profile',
        builder: (context, state) => const CreateProfileScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return AppShell(currentLocation: state.matchedLocation, child: child);
        },
        routes: [
          GoRoute(
            path: '/yatri',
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
              ),
              GoRoute(
                path: 'profile',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProfileTabScreen()),
              ),
            ],
          ),
          GoRoute(
            path: '/abhibhavak',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AbhibhavakFollowingScreen()),
            routes: [
              GoRoute(
                path: 'map/:id',
                pageBuilder: (context, state) => NoTransitionPage(
                  child: AbhibhavakMapScreen(
                    yatriId: state.pathParameters['id'] ?? 'sita',
                  ),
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

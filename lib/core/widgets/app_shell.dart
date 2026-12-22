import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/app_providers.dart';
import '../../data/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Mode-aware scaffold shell with bottom navigation bar and responsive width constraint.
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  final Widget child;
  final String currentLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final activeTrip = ref.watch(activeTripProvider);
    final isAbhibhavak = mode == AppMode.abhibhavak;
    final bgColor = isAbhibhavak ? AppColors.abhibhavakBg : AppColors.white;
    final activeColor = isAbhibhavak ? AppColors.navy : AppColors.teal;

    final tabs = isAbhibhavak
        ? const [
            _NavTab(
              label: 'Following',
              route: '/abhibhavak',
              icon: Icons.people_outline_rounded,
              activeIcon: Icons.people_rounded,
            ),
            _NavTab(
              label: 'History',
              route: '/abhibhavak/history',
              icon: Icons.history_rounded,
              activeIcon: Icons.history_rounded,
            ),
            _NavTab(
              label: 'Profile',
              route: '/abhibhavak/profile',
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
            ),
          ]
        : [
            _NavTab(
              label: 'Home',
              route: activeTrip != null ? '/yatri/live' : '/yatri',
              icon: Icons.explore_outlined,
              activeIcon: Icons.explore_rounded,
            ),
            const _NavTab(
              label: 'My trips',
              route: '/yatri/trips',
              icon: Icons.route_outlined,
              activeIcon: Icons.route_rounded,
            ),
            const _NavTab(
              label: 'Profile',
              route: '/yatri/profile',
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
            ),
          ];

    int activeIndex = 0;
    if (currentLocation.contains('trips') ||
        currentLocation.contains('history')) {
      activeIndex = 1;
    } else if (currentLocation.endsWith('/profile')) {
      activeIndex = 2;
    }

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: child,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              color: bgColor,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.screenHorizontalPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(height: 1, color: AppColors.border),
                  SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => context.go(tabs[i].route),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    i == activeIndex
                                        ? tabs[i].activeIcon
                                        : tabs[i].icon,
                                    size: 21,
                                    color: i == activeIndex
                                        ? activeColor
                                        : AppColors.mutedText,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    tabs[i].label,
                                    style: AppTheme.navLabel.copyWith(
                                      color: i == activeIndex
                                          ? activeColor
                                          : AppColors.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab {
  const _NavTab({
    required this.label,
    required this.route,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData activeIcon;
}

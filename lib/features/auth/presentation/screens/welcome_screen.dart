import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../app/router/app_routes.dart';

/// Screen 1: Welcome screen with logo, tagline, and primary auth actions.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenHorizontalPadding,
                AppTheme.screenTopPadding,
                AppTheme.screenHorizontalPadding,
                AppTheme.screenBottomPadding,
              ),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _Logo(),
                      const SizedBox(height: 18),
                      Text(
                        'Peace of Mind for\nEvery Journey',
                        textAlign: TextAlign.center,
                        style: AppTheme.welcomeTitle,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Travel as a Yatri. Follow loved ones as an Abhibhavak. One app, one profile.',
                        textAlign: TextAlign.center,
                        style: AppTheme.body,
                      ),
                      const SizedBox(height: 36),
                      PrimaryButton(
                        label: 'Create my profile',
                        variant: PrimaryButtonVariant.filledNavy,
                        onPressed: () => context.go(AppRoutes.register),
                      ),
                      const SizedBox(height: AppTheme.blockGap),
                      PrimaryButton(
                        label: 'I already have a profile',
                        variant: PrimaryButtonVariant.outlinedNavy,
                        onPressed: () {
                          context.go(AppRoutes.login);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo in a 240 x 140 box. The artwork fills its file to the edges, so
/// the padding gives it its place and size in the box.
class _Logo extends StatelessWidget {
  const _Logo();

  static const _width = 160.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    height: 140,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(40, 34, 40, 20),
      child: Image.asset(
        'assets/yatra-bharosa-logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        // Exactly the pixels this screen shows: shrinking the full image while
        // drawing makes its edges jagged.
        cacheWidth: (_width * MediaQuery.devicePixelRatioOf(context)).ceil(),
      ),
    ),
  );
}

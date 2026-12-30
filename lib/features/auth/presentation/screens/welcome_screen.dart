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
                      Image.asset(
                        'assets/logo.png',
                        width: 240,
                        fit: BoxFit.contain,
                      ),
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

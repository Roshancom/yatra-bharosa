import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../controllers/session_controller.dart';

/// Shown while the saved session and profile are being restored. If that
/// fails (for example offline on the very first start after sign-in) it offers
/// a retry or a sign-out instead of leaving the user stuck.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: switch (session) {
          AsyncError(:final error) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ErrorStateView(
                failure: ErrorMapper.map(error),
                onRetry: () => ref.read(sessionProvider.notifier).refresh(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: PrimaryButton(
                  label: 'Sign out',
                  variant: PrimaryButtonVariant.outlinedNavy,
                  onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                ),
              ),
            ],
          ),
          _ => const LoadingStateView(message: 'Opening Yatra Bharosa…'),
        },
      ),
    );
  }
}

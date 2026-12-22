import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/mode_switch.dart';
import '../../core/widgets/person_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Shared Profile tab displaying the user's single Yatra Bharosa profile and safety config.
class ProfileTabScreen extends ConsumerWidget {
  const ProfileTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final profile = ref.watch(userProfileProvider) ??
        ref.read(tripRepositoryProvider).getDefaultProfile();
    final activeTrip = ref.watch(activeTripProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenHorizontalPadding,
        AppTheme.screenTopPadding,
        AppTheme.screenHorizontalPadding,
        AppTheme.screenBottomPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ModeSwitch(
            mode: mode,
            onChanged: (nextMode) {
              ref.read(appModeProvider.notifier).setMode(nextMode);
              if (nextMode == AppMode.abhibhavak) {
                context.go('/abhibhavak/profile');
              } else {
                context.go('/yatri/profile');
              }
            },
          ),
          const SizedBox(height: 18),
          Text('Profile', style: AppTheme.h1),
          const SizedBox(height: 16),
          AppCard(
            mode: mode,
            child: Row(
              children: [
                PersonAvatar(
                  initial: profile.initial,
                  color: mode == AppMode.abhibhavak
                      ? AppColors.navy
                      : AppColors.teal,
                  size: 52,
                  fontSize: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        style: GoogleFonts.inter(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(profile.phoneNumber, style: AppTheme.body),
                      Text(profile.city, style: AppTheme.body),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          SizedBox(
            width: double.infinity,
            child: AppCard(
              mode: mode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('SAFETY & SYNC ARCHITECTURE',
                      style: AppTheme.labelUppercase),
                  const SizedBox(height: 8),
                  Text(
                    profile.emergencyContact != null &&
                            profile.emergencyContact!.isNotEmpty
                        ? 'Emergency contact: ${profile.emergencyContact}'
                        : 'Emergency contact: Not set (add one for SOS alerts)',
                    style: AppTheme.bodyPrimary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Connectivity mode: Online → SMS fallback → Offline local queue',
                    style: AppTheme.body,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Edit profile',
            variant: PrimaryButtonVariant.outlinedNavy,
            onPressed: () => context.go('/create-profile'),
          ),
          if (activeTrip != null) ...[
            const SizedBox(height: AppTheme.blockGap),
            PrimaryButton(
              label: 'Return to live trip',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: () {
                ref.read(appModeProvider.notifier).setMode(AppMode.yatri);
                context.go('/yatri/live');
              },
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () {
                if (activeTrip != null) {
                  ref.read(activeTripProvider.notifier).endTrip();
                }
                ref.read(userProfileProvider.notifier).signOut();
              },
              child: Text(
                'Sign out',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.red,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

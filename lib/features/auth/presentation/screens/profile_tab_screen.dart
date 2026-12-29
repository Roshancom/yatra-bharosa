import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../../trips/trips_di.dart';
import '../../../family/family_di.dart';
import '../../../../core/config/app_env.dart';
import '../controllers/session_controller.dart';
import '../../../../app/router/app_routes.dart';

/// Shared Profile tab displaying the user's single Yatra Bharosa profile and safety config.
class ProfileTabScreen extends ConsumerWidget {
  const ProfileTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final profile = ref.watch(userProfileProvider);
    final account = ref.watch(authUserProvider);
    // Only reachable with a profile (router guard); render nothing while the
    // session is being torn down.
    if (profile == null) return const SizedBox.shrink();
    final activeTrip = ref.watch(currentTripProvider).value;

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
                context.go(AppRoutes.abhibhavakProfile);
              } else {
                context.go(AppRoutes.yatriProfile);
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
                      if (account?.email != null)
                        Text(account!.email!, style: AppTheme.body),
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
                  Text(
                    'SAFETY & SYNC ARCHITECTURE',
                    style: AppTheme.labelUppercase,
                  ),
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
            onPressed: () => context.go(AppRoutes.createProfile),
          ),
          const SizedBox(height: AppTheme.blockGap),
          PrimaryButton(
            label: 'Family & invite codes',
            variant: PrimaryButtonVariant.outlinedNavy,
            onPressed: () => context.push(AppRoutes.family),
          ),
          if (activeTrip != null) ...[
            const SizedBox(height: AppTheme.blockGap),
            PrimaryButton(
              label: 'Return to live trip',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: () {
                ref.read(appModeProvider.notifier).setMode(AppMode.yatri);
                context.go(AppRoutes.yatriLive);
              },
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () async {
                try {
                  // Stop GPS recording first: a trip must not keep recording
                  // for a traveller who is no longer signed in. The trip is
                  // kept in their history.
                  if (activeTrip != null) {
                    await ref
                        .read(tripTrackingCoordinatorProvider)
                        .end(activeTrip.id);
                  }
                  // End family sharing on the server while still signed in.
                  if (!await _sharingSettled(ref) && context.mounted) {
                    final proceed = await _confirmUnsettledSignOut(context);
                    if (!proceed) return;
                  }
                  await ref.read(sessionProvider.notifier).signOut();
                } on AppFailure catch (failure) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(failure.userMessage)));
                }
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

/// Sends pending sharing changes (stop / trip ended) while still signed in.
/// True when nothing about sharing is left unconfirmed by the server.
Future<bool> _sharingSettled(WidgetRef ref) async {
  if (!ref.read(appEnvProvider).isSupabaseConfigured) return true;
  final sync = ref.read(tripShareSyncProvider);
  await sync.syncNow();
  return sync.isSettled();
}

Future<bool> _confirmUnsettledSignOut(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sharing not stopped yet'),
        content: const Text(
          'The phone could not reach the server to stop sharing your trip. '
          'Until you sign in again while online, your family can still see '
          'the last position they received.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay signed in'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out anyway'),
          ),
        ],
      ),
    ) ??
    false;

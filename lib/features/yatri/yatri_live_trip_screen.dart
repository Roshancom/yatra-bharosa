import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/person_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/route_map.dart';
import '../../core/widgets/speed_gauge.dart';
import '../../core/widgets/stat_card.dart';
import '../../core/widgets/status_chip.dart';
import '../../core/widgets/trip_status_widgets.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Screen 4: Yatri Live trip — route map, checkpoints, connectivity sync, SOS, guardians.
class YatriLiveTripScreen extends ConsumerWidget {
  const YatriLiveTripScreen({super.key});

  String _formatGuardianMessage(List<Guardian> guardians) {
    if (guardians.isEmpty) {
      return 'No Abhibhavak selected for this trip.';
    }
    if (guardians.length == 1) {
      return '${guardians.first.name} is following your trip.';
    }
    if (guardians.length == 2) {
      return '${guardians[0].name} and ${guardians[1].name} are following your trip.';
    }
    return '${guardians[0].name}, ${guardians[1].name}, and ${guardians.length - 2} more are following your trip.';
  }

  Future<void> _confirmSos(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        ),
        title: Text(
          'Trigger SOS Emergency?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.red,
          ),
        ),
        content: Text(
          'This immediately sends your latest GPS checkpoint and tracking link to your selected Abhibhavak contacts and emergency number (via SMS fallback if offline).',
          style: AppTheme.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: AppColors.white,
              elevation: 0,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Send SOS Alert'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(activeTripProvider.notifier).triggerSos();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('SOS alert sent to guardians and emergency contacts.'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTrip = ref.watch(activeTripProvider);
    final guardians = ref.watch(guardiansProvider);
    final repo = ref.read(tripRepositoryProvider);

    // Fallback to mock Kathmandu-Pokhara trip if navigated directly.
    final trip = activeTrip ??
        repo.buildActiveTrip(
          origin: 'Kathmandu',
          destination: 'Pokhara',
          guardians: guardians.take(2).toList(),
        );

    final isLive = activeTrip != null;
    final currentCpName = trip.currentCheckpoint?.name ?? trip.origin;

    final (statusLabel, statusTone) = trip.isSosActive
        ? ('SOS Active', StatusChipTone.offline)
        : trip.connectivity == ConnectivityChannel.offlineBuffered
            ? ('Offline', StatusChipTone.offline)
            : trip.isDelayed
                ? ('Delayed', StatusChipTone.warning)
                : ('Live', StatusChipTone.live);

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
          Row(
            children: [
              Expanded(
                child: Text(
                  trip.routeTitle,
                  style: AppTheme.h1,
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(label: statusLabel, tone: statusTone),
            ],
          ),
          if (trip.isSosActive) ...[
            const SizedBox(height: AppTheme.blockGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.redBg,
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sos_rounded, color: AppColors.red, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SOS alert active near $currentCpName. Guardians notified.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.red,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(activeTripProvider.notifier).resolveSos(),
                    child: const Text(
                      'Mark safe',
                      style: TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTheme.blockGap),
          AppCard(
            mode: AppMode.yatri,
            padding: const EdgeInsets.all(12),
            child: RouteMap(
              progress: trip.progress,
              height: 176,
              checkpoints: trip.checkpoints,
              isOffline:
                  trip.connectivity == ConnectivityChannel.offlineBuffered,
              isSosActive: trip.isSosActive,
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          AppCard(
            mode: AppMode.yatri,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            child: Center(
              child: SpeedGauge(speedKmh: trip.speedKmh),
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Distance left',
                  value: '${trip.distanceLeftKm} km',
                  mode: AppMode.yatri,
                ),
              ),
              const SizedBox(width: AppTheme.blockGap),
              Expanded(
                child: StatCard(
                  label: 'Travelled',
                  value: '${trip.travelledKm} km',
                  mode: AppMode.yatri,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.blockGap),
          ConnectivityStatusCard(
            mode: AppMode.yatri,
            connectivity: trip.connectivity,
            batteryPercent: trip.batteryPercent,
            lastSyncedLabel: trip.lastSyncedLabel,
            unsyncedCount: trip.unsyncedCount,
            onChannelChanged: isLive
                ? (channel) => ref
                    .read(activeTripProvider.notifier)
                    .setConnectivity(channel)
                : null,
          ),
          if (isLive) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ActionChipButton(
                  icon: Icons.fast_forward_rounded,
                  label: 'Advance checkpoint',
                  onTap: () => ref
                      .read(activeTripProvider.notifier)
                      .simulateProgressStep(),
                ),
                _ActionChipButton(
                  icon: Icons.schedule_rounded,
                  label: trip.isDelayed ? 'Clear delay' : 'Report delay',
                  onTap: () => ref
                      .read(activeTripProvider.notifier)
                      .toggleDelayedStatus(),
                ),
                _ActionChipButton(
                  icon: Icons.share_rounded,
                  label: 'Share link',
                  onTap: () => showFamilyTrackingLinkSheet(
                    context,
                    trackingLink: trip.trackingLink,
                    routeTitle: trip.routeTitle,
                    currentCheckpoint: currentCpName,
                    expectedArrival: trip.expectedArrival,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTheme.blockGap),
          CheckpointTimelineCard(
            mode: AppMode.yatri,
            checkpoints: trip.checkpoints,
          ),
          const SizedBox(height: AppTheme.blockGap),
          AppCard(
            mode: AppMode.yatri,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                _OverlappingAvatars(guardians: trip.guardians),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _formatGuardianMessage(trip.guardians),
                    style: AppTheme.bodyPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          TripEventsCard(
            mode: AppMode.yatri,
            events: trip.events,
          ),
          const SizedBox(height: AppTheme.blockGap),
          if (isLive && !trip.isSosActive) ...[
            SizedBox(
              width: double.infinity,
              height: AppTheme.buttonMinHeight,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.sos_rounded, size: 20),
                label: const Text('SOS Emergency'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
                  ),
                  textStyle: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => _confirmSos(context, ref),
              ),
            ),
            const SizedBox(height: AppTheme.blockGap),
          ],
          PrimaryButton(
            label: 'End travel',
            variant: PrimaryButtonVariant.outlinedNavy,
            onPressed: () {
              ref.read(activeTripProvider.notifier).endTrip();
              context.go('/yatri');
            },
          ),
        ],
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: AppColors.navy),
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.navy,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.white,
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

class _OverlappingAvatars extends StatelessWidget {
  const _OverlappingAvatars({required this.guardians});

  final List<Guardian> guardians;

  @override
  Widget build(BuildContext context) {
    final visible = guardians.take(3).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }

    const avatarSize = 36.0;
    const overlapStep = 24.0;
    final totalWidth = avatarSize + (visible.length - 1) * overlapStep;

    return SizedBox(
      width: totalWidth,
      height: avatarSize,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * overlapStep,
              child: PersonAvatar(
                initial: visible[i].initial,
                color: visible[i].avatarColor,
                size: avatarSize,
                fontSize: 14,
                borderColor: i == 0 ? null : AppColors.cardTint,
                borderWidth: i == 0 ? 0 : 2,
              ),
            ),
        ],
      ),
    );
  }
}

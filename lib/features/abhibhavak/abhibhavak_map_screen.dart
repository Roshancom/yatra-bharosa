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
import '../../core/widgets/stat_card.dart';
import '../../core/widgets/status_chip.dart';
import '../../core/widgets/trip_status_widgets.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Screen 6: Abhibhavak Map — live view of a followed Yatri's journey, checkpoints & alerts.
class AbhibhavakMapScreen extends ConsumerWidget {
  const AbhibhavakMapScreen({
    super.key,
    required this.yatriId,
  });

  final String yatriId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yatris = ref.watch(followedYatrisProvider);
    final yatri = yatris.firstWhere(
      (y) => y.id == yatriId,
      orElse: () => yatris.first,
    );

    final (chipLabel, chipTone) = yatri.isSosActive
        ? ('SOS Alert', StatusChipTone.offline)
        : yatri.connectivity == ConnectivityChannel.offlineBuffered
            ? ('Offline', StatusChipTone.offline)
            : yatri.connectivity == ConnectivityChannel.smsFallback
                ? ('SMS Sync', StatusChipTone.warning)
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
          TextButton.icon(
            onPressed: () => context.go('/abhibhavak'),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Following'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.navy,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              PersonAvatar(
                initial: yatri.initial,
                color: yatri.avatarColor,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      yatri.name,
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'To ${yatri.destination ?? ''} · Live now',
                      style: AppTheme.body,
                    ),
                  ],
                ),
              ),
              StatusChip(label: chipLabel, tone: chipTone),
            ],
          ),
          if (yatri.isSosActive) ...[
            const SizedBox(height: AppTheme.blockGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.redBg,
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sos_rounded, color: AppColors.red, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${yatri.name} triggered an SOS emergency alert. Please call immediately.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            mode: AppMode.abhibhavak,
            padding: const EdgeInsets.all(14),
            child: RouteMap(
              progress: yatri.progress,
              height: 244,
              checkpoints: yatri.checkpoints,
              isOffline:
                  yatri.connectivity == ConnectivityChannel.offlineBuffered,
              isSosActive: yatri.isSosActive,
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Speed',
                  value: '${yatri.speedKmh} km/h',
                  mode: AppMode.abhibhavak,
                ),
              ),
              const SizedBox(width: AppTheme.blockGap),
              Expanded(
                child: StatCard(
                  label: 'Distance left',
                  value: '${yatri.distanceLeftKm} km',
                  mode: AppMode.abhibhavak,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.blockGap),
          SizedBox(
            width: double.infinity,
            child: AppCard(
              mode: AppMode.abhibhavak,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('EXPECTED ARRIVAL', style: AppTheme.labelUppercase),
                  const SizedBox(height: 6),
                  Text(
                    yatri.expectedArrival ?? '5:30 PM',
                    style: AppTheme.bigNumber,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    yatri.lastUpdateText ??
                        'Last update: just now · near Mugling',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.blockGap),
          ConnectivityStatusCard(
            mode: AppMode.abhibhavak,
            connectivity: yatri.connectivity,
            batteryPercent: yatri.batteryPercent ?? 76,
            lastSyncedLabel: 'Just now',
          ),
          if (yatri.checkpoints.isNotEmpty) ...[
            const SizedBox(height: AppTheme.blockGap),
            CheckpointTimelineCard(
              mode: AppMode.abhibhavak,
              checkpoints: yatri.checkpoints,
            ),
          ],
          if (yatri.events.isNotEmpty) ...[
            const SizedBox(height: AppTheme.blockGap),
            TripEventsCard(
              mode: AppMode.abhibhavak,
              events: yatri.events,
            ),
          ],
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Call ${yatri.name}',
            variant: PrimaryButtonVariant.filledNavy,
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Calling ${yatri.name} (${yatri.phoneNumber})'),
                  backgroundColor: AppColors.navy,
                ),
              );
            },
          ),
          if (yatri.trackingLink != null) ...[
            const SizedBox(height: AppTheme.blockGap),
            PrimaryButton(
              label: 'Share web tracking link',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () => showFamilyTrackingLinkSheet(
                context,
                trackingLink: yatri.trackingLink!,
                routeTitle: yatri.routeLabel,
                currentCheckpoint: 'Mugling',
                expectedArrival: yatri.expectedArrival ?? '5:30 PM',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

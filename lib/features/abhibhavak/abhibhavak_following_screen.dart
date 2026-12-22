import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/mode_switch.dart';
import '../../core/widgets/person_tile.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Screen 5: Abhibhavak Following — list of Yatris who added the user.
class AbhibhavakFollowingScreen extends ConsumerWidget {
  const AbhibhavakFollowingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final activeTrip = ref.watch(activeTripProvider);
    final yatris = ref.watch(followedYatrisProvider);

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
              if (nextMode == AppMode.yatri) {
                context.go(activeTrip != null ? '/yatri/live' : '/yatri');
              }
            },
          ),
          const SizedBox(height: 18),
          Text('People you follow', style: AppTheme.h1),
          const SizedBox(height: 8),
          Text(
            'Yatris who added you as their Abhibhavak.',
            style: AppTheme.body,
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < yatris.length; i++) ...[
            _FollowedYatriCard(
              yatri: yatris[i],
              onTap: yatris[i].status == TripStatus.live
                  ? () => context.go('/abhibhavak/map/${yatris[i].id}')
                  : null,
            ),
            if (i < yatris.length - 1) const SizedBox(height: AppTheme.blockGap),
          ],
        ],
      ),
    );
  }
}

class _FollowedYatriCard extends StatelessWidget {
  const _FollowedYatriCard({
    required this.yatri,
    this.onTap,
  });

  final FollowedYatri yatri;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isLive = yatri.status == TripStatus.live;
    final isScheduled = yatri.status == TripStatus.scheduled;

    final (chipLabel, chipTone) = yatri.isSosActive
        ? ('SOS', StatusChipTone.offline)
        : yatri.connectivity == ConnectivityChannel.offlineBuffered
            ? ('Offline', StatusChipTone.offline)
            : yatri.connectivity == ConnectivityChannel.smsFallback
                ? ('SMS', StatusChipTone.warning)
                : ('Live', StatusChipTone.live);

    return AppCard(
      mode: AppMode.abhibhavak,
      onTap: onTap,
      border: yatri.isSosActive
          ? Border.all(color: AppColors.red.withValues(alpha: 0.5), width: 1.5)
          : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      yatri.routeLabel,
                      style: AppTheme.body,
                    ),
                  ],
                ),
              ),
              if (isLive)
                StatusChip(
                  label: chipLabel,
                  tone: chipTone,
                )
              else if (isScheduled && yatri.scheduledLabel != null)
                StatusChip(
                  label: yatri.scheduledLabel!,
                  tone: StatusChipTone.scheduled,
                ),
            ],
          ),
          if (isLive) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: yatri.progress,
                minHeight: 6,
                backgroundColor: AppColors.progressTrack,
                valueColor: AlwaysStoppedAnimation<Color>(
                  yatri.isSosActive ? AppColors.red : AppColors.teal,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${yatri.distanceLeftKm} km left · ${yatri.speedKmh} km/h',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.mutedText,
                    ),
                  ),
                ),
                if (yatri.batteryPercent != null)
                  Text(
                    'Bat ${yatri.batteryPercent}%',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: (yatri.batteryPercent! <= 15)
                          ? AppColors.red
                          : AppColors.mutedText,
                    ),
                  ),
              ],
            ),
            if (yatri.lastUpdateText != null) ...[
              const SizedBox(height: 4),
              Text(
                yatri.lastUpdateText!,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.mutedText,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

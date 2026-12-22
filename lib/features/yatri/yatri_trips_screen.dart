import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/mode_switch.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Yatri My trips tab listing past journeys.
class YatriTripsScreen extends ConsumerWidget {
  const YatriTripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final trips = ref.watch(yatriHistoryProvider);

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
                context.go('/abhibhavak/history');
              }
            },
          ),
          const SizedBox(height: 18),
          Text('My trips', style: AppTheme.h1),
          const SizedBox(height: 6),
          Text(
            'Your recent journeys shared with Abhibhavak.',
            style: AppTheme.body,
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < trips.length; i++) ...[
            AppCard(
              mode: AppMode.yatri,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trips[i].route,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${trips[i].dateLabel} · ${trips[i].distanceKm} km',
                          style: AppTheme.body,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const StatusChip(
                    label: 'Completed',
                    tone: StatusChipTone.scheduled,
                  ),
                ],
              ),
            ),
            if (i < trips.length - 1) const SizedBox(height: AppTheme.blockGap),
          ],
        ],
      ),
    );
  }
}

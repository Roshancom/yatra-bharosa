import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../controllers/following_controllers.dart';
import '../../../../app/router/app_routes.dart';

/// Abhibhavak History tab listing completed trips of followed Yatris.
class AbhibhavakHistoryScreen extends ConsumerWidget {
  const AbhibhavakHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final history = ref.watch(abhibhavakHistoryProvider);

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
                context.go(AppRoutes.yatriTrips);
              }
            },
          ),
          const SizedBox(height: 18),
          Text('History', style: AppTheme.h1),
          const SizedBox(height: 6),
          Text('Past journeys from people you follow.', style: AppTheme.body),
          const SizedBox(height: 18),
          for (var i = 0; i < history.length; i++) ...[
            AppCard(
              mode: AppMode.abhibhavak,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${history[i].personName} · ${history[i].route}',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${history[i].dateLabel} · ${history[i].distanceKm} km',
                          style: AppTheme.body,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const StatusChip(label: 'Arrived', tone: StatusChipTone.live),
                ],
              ),
            ),
            if (i < history.length - 1)
              const SizedBox(height: AppTheme.blockGap),
          ],
        ],
      ),
    );
  }
}

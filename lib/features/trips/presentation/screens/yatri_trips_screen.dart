import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/tracking/trip_format.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';

/// Yatri "My trips": completed trips recorded on this phone, newest first.
class YatriTripsScreen extends ConsumerWidget {
  const YatriTripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final trips = ref.watch(completedTripsProvider);
    final current = ref.watch(currentTripProvider).value;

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
                context.go(AppRoutes.abhibhavakHistory);
              }
            },
          ),
          const SizedBox(height: 18),
          Text('My trips', style: AppTheme.h1),
          const SizedBox(height: 6),
          Text('Trips recorded on this phone.', style: AppTheme.body),
          const SizedBox(height: 18),
          if (current != null) ...[
            _TripTile(
              trip: current,
              onTap: () => context.go(AppRoutes.yatriLive),
            ),
            const SizedBox(height: AppTheme.blockGap),
          ],
          switch (trips) {
            AsyncValue(:final value?) when value.isEmpty =>
              current != null
                  ? const SizedBox.shrink()
                  : const EmptyStateView(
                      title: 'No trips yet',
                      message:
                          'Trips you record appear here with their route, '
                          'distance and time.',
                      icon: Icons.map_outlined,
                    ),
            AsyncValue(:final value?) => Column(
              children: [
                for (var i = 0; i < value.length; i++) ...[
                  _TripTile(
                    trip: value[i],
                    onTap: () =>
                        context.go(AppRoutes.yatriTripDetail(value[i].id)),
                  ),
                  if (i < value.length - 1)
                    const SizedBox(height: AppTheme.blockGap),
                ],
              ],
            ),
            AsyncError(:final error) => ErrorStateView(
              failure: ErrorMapper.map(error),
              onRetry: () => ref.invalidate(completedTripsProvider),
            ),
            _ => const LoadingStateView(),
          },
        ],
      ),
    );
  }
}

class _TripTile extends StatelessWidget {
  const _TripTile({required this.trip, required this.onTap});

  final RecordedTrip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final end = trip.endedAt ?? DateTime.now().toUtc();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: AppCard(
          mode: AppMode.yatri,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${TripFormat.formatDate(trip.startedAt)} · '
                      '${TripFormat.formatDistance(trip.distanceMeters)} · '
                      '${TripFormat.formatDuration(trip.movingDuration(end))}',
                      style: AppTheme.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TripPhaseChip(phase: trip.phase),
            ],
          ),
        ),
      ),
    );
  }
}

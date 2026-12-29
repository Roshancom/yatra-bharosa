import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/presentation/avatar_palette.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/person_tile.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../../trips/domain/tracking/trip_format.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../controllers/shared_trip_controllers.dart';

/// Abhibhavak home: trips family members are sharing with me right now.
class SharedTripsScreen extends ConsumerWidget {
  const SharedTripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final activeTrip = ref.watch(currentTripProvider).value;
    final shared = ref.watch(sharedWithMeProvider);
    final now = ref.watch(clockTickProvider).value ?? DateTime.now();

    return RefreshIndicator(
      onRefresh: () => ref
          .refresh(sharedWithMeProvider.future)
          .then((_) {}, onError: (_) {}),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.screenHorizontalPadding,
          AppTheme.screenTopPadding,
          AppTheme.screenHorizontalPadding,
          AppTheme.screenBottomPadding,
        ),
        children: [
          ModeSwitch(
            mode: mode,
            onChanged: (nextMode) {
              ref.read(appModeProvider.notifier).setMode(nextMode);
              if (nextMode == AppMode.yatri) {
                context.go(
                  activeTrip != null ? AppRoutes.yatriLive : AppRoutes.yatri,
                );
              }
            },
          ),
          const SizedBox(height: 18),
          Text('Shared with you', style: AppTheme.h1),
          const SizedBox(height: 8),
          Text(
            'Trips your family is sharing with you right now.',
            style: AppTheme.body,
          ),
          const SizedBox(height: 18),
          ...switch (shared) {
            AsyncData(:final value) when value.isEmpty => [
              const EmptyStateView(
                icon: Icons.people_outline_rounded,
                title: 'No trips shared with you',
                message:
                    'When a family member shares a trip with you, it shows '
                    'here. To become family, enter their invite code.',
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Family & invite codes',
                variant: PrimaryButtonVariant.outlinedNavy,
                onPressed: () => context.push(AppRoutes.family),
              ),
            ],
            AsyncData(:final value) => [
              for (var i = 0; i < value.length; i++) ...[
                _SharedTripCard(
                  item: value[i],
                  now: now,
                  color: AvatarPalette.at(i),
                  onTap: () =>
                      context.go(AppRoutes.abhibhavakMap(value[i].trip.id)),
                ),
                const SizedBox(height: AppTheme.blockGap),
              ],
              TextButton(
                onPressed: () => context.push(AppRoutes.family),
                child: const Text('Family & invite codes'),
              ),
            ],
            AsyncError(:final error) => [
              ErrorStateView(
                failure: ErrorMapper.map(error),
                onRetry: () => ref.invalidate(sharedWithMeProvider),
              ),
            ],
            _ => [const LoadingStateView(message: 'Loading shared trips…')],
          },
        ],
      ),
    );
  }
}

class _SharedTripCard extends StatelessWidget {
  const _SharedTripCard({
    required this.item,
    required this.now,
    required this.color,
    required this.onTap,
  });

  final SharedTripItem item;
  final DateTime now;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trip = item.trip;
    final view = SharedTripView(trip: trip);
    final positionAt = view.positionAt;
    final fresh = view.freshnessAt(now);
    final catchingUp = view.isCatchingUpAt(now);
    return AppCard(
      mode: AppMode.abhibhavak,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(
                initial: item.name.isEmpty ? '?' : item.name[0].toUpperCase(),
                color: color,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(trip.title, style: AppTheme.body),
                  ],
                ),
              ),
              StatusChip(
                label: catchingUp
                    ? 'Catching up'
                    : switch (fresh) {
                        TravellerFreshness.current => 'Live',
                        TravellerFreshness.delayed => 'Delayed',
                        TravellerFreshness.stale => 'No recent update',
                        TravellerFreshness.unknown => 'Waiting',
                      },
                tone: fresh == TravellerFreshness.current && !catchingUp
                    ? StatusChipTone.live
                    : StatusChipTone.warning,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            positionAt == null
                ? 'No location received yet'
                : 'Position from ${TripFormat.formatClock(positionAt)} '
                      '(${TripFormat.formatAgo(positionAt, now)})',
            style: AppTheme.body,
          ),
        ],
      ),
    );
  }
}

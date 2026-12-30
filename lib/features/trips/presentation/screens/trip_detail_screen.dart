import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/stat_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/track_point.dart';
import '../../domain/tracking/trip_format.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';

/// One recorded trip: full route on the map and its numbers.
class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripByIdProvider(tripId));
    return switch (trip) {
      AsyncValue(:final value?) => _TripDetailBody(trip: value),
      AsyncValue(hasValue: true) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const EmptyStateView(
            title: 'Trip not found',
            message: 'It may belong to another account on this phone.',
          ),
          TextButton(
            onPressed: () => context.go(AppRoutes.yatriTrips),
            child: const Text('Back to My trips'),
          ),
        ],
      ),
      AsyncError(:final error) => ErrorStateView(
        failure: ErrorMapper.map(error),
        onRetry: () => ref.invalidate(tripByIdProvider(tripId)),
      ),
      _ => const LoadingStateView(),
    };
  }
}

class _TripDetailBody extends ConsumerWidget {
  const _TripDetailBody({required this.trip});

  final RecordedTrip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points =
        ref.watch(tripPointsProvider(trip.id)).value ?? const <TrackPoint>[];
    final end = trip.endedAt ?? DateTime.now().toUtc();
    final maxSpeed = points
        .map((p) => p.speedMps ?? 0)
        .fold<double>(0, (a, b) => b > a ? b : a);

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
              IconButton(
                tooltip: 'Back to My trips',
                onPressed: () => context.go(AppRoutes.yatriTrips),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: AppColors.navy,
                ),
              ),
              Expanded(child: Text(trip.title, style: AppTheme.h1)),
              TripPhaseChip(phase: trip.phase),
            ],
          ),
          const SizedBox(height: AppTheme.blockGap),
          TripRouteMap(
            points: points,
            height: 300,
            emptyMessage: 'No GPS points were recorded on this trip.',
          ),
          const SizedBox(height: AppTheme.blockGap),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Distance',
                  value: TripFormat.formatDistance(trip.distanceMeters),
                ),
              ),
              const SizedBox(width: AppTheme.blockGap),
              Expanded(
                child: StatCard(
                  label: 'Moving time',
                  value: TripFormat.formatDuration(trip.movingDuration(end)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.blockGap),
          AppCard(
            mode: AppMode.yatri,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: Column(
              children: [
                TripInfoRow(
                  label: 'Started',
                  value: TripFormat.formatDateTime(trip.startedAt),
                ),
                TripInfoRow(
                  label: 'Ended',
                  value: trip.endedAt == null
                      ? 'In progress'
                      : TripFormat.formatDateTime(trip.endedAt!),
                ),
                if (trip.pausedTotal > Duration.zero)
                  TripInfoRow(
                    label: 'Paused for',
                    value: TripFormat.formatDuration(trip.pausedTotal),
                  ),
                TripInfoRow(
                  label: 'Average speed',
                  value: '${trip.averageSpeedKmh(end).toStringAsFixed(1)} km/h',
                ),
                TripInfoRow(
                  label: 'Top speed',
                  value: '${TripFormat.kmh(maxSpeed)} km/h',
                ),
                TripInfoRow(label: 'GPS points', value: '${trip.pointCount}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

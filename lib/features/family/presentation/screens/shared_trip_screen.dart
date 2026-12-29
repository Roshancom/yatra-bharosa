import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../trips/domain/entities/track_point.dart';
import '../../../trips/domain/tracking/trip_format.dart';
import '../../../trips/presentation/controllers/trip_tracking_controllers.dart';
import '../../../trips/presentation/widgets/recorded_trip_widgets.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';
import '../controllers/shared_trip_controllers.dart';
import '../widgets/sharing_widgets.dart';

/// A guardian following one shared trip live (Supabase Realtime), with the
/// last synchronised position and time and the connection status.
class SharedTripScreen extends ConsumerWidget {
  const SharedTripScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(sharedTripViewProvider(tripId));
    final now = ref.watch(clockTickProvider).value ?? DateTime.now();
    final notifier = ref.read(sharedTripViewProvider(tripId).notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenHorizontalPadding,
        AppTheme.screenTopPadding,
        AppTheme.screenHorizontalPadding,
        AppTheme.screenBottomPadding,
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go(AppRoutes.abhibhavak),
            ),
            Expanded(
              child: Text(
                view.title ?? 'Shared trip',
                style: AppTheme.h1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...switch (view.access) {
          TripAccess.loading when view.failure != null => [
            ErrorStateView(failure: view.failure!, onRetry: notifier.refresh),
          ],
          TripAccess.loading => [
            const LoadingStateView(message: 'Loading trip…'),
          ],
          TripAccess.granted => _live(view, now, notifier),
          final ended => [
            _AccessEnded(access: ended),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Back to shared trips',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () {
                ref.invalidate(sharedWithMeProvider);
                context.go(AppRoutes.abhibhavak);
              },
            ),
          ],
        },
      ],
    );
  }

  List<Widget> _live(
    SharedTripView view,
    DateTime now,
    SharedTripViewNotifier notifier,
  ) {
    final trip = view.trip!;
    final synced = trip.lastSyncedAt;
    final positionAt = view.positionAt;
    final freshness = view.freshnessAt(now);
    final catchingUp = view.isCatchingUpAt(now);
    final current = freshness == TravellerFreshness.current;
    return [
      Row(
        children: [
          LiveStatusChip(
            connection: view.connection,
            freshness: freshness,
            catchingUp: catchingUp,
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: notifier.refresh,
          ),
        ],
      ),
      if (view.connection == LiveConnection.offline || view.failure != null)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: NoticeBanner(
            tone: NoticeTone.warning,
            icon: Icons.cloud_off_rounded,
            message:
                'You are not connected. Showing the last position received; '
                'it will update when your connection returns.',
          ),
        )
      else if (catchingUp && positionAt != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: NoticeBanner(
            tone: NoticeTone.info,
            icon: Icons.cloud_sync_rounded,
            message:
                'Their phone is back online and is sending the positions it '
                'saved without internet. The position shown is from '
                '${TripFormat.formatClock(positionAt)}, not live.',
          ),
        )
      else if (positionAt != null && !current)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: NoticeBanner(
            tone: NoticeTone.warning,
            icon: Icons.signal_cellular_connected_no_internet_0_bar_rounded,
            message:
                'Last known position is from '
                '${TripFormat.formatClock(positionAt)} '
                '(${now.difference(positionAt).inMinutes} min ago). They may '
                'have no signal; their phone keeps recording and sends the '
                'positions when it is back online.',
          ),
        ),
      const SizedBox(height: 12),
      TripRouteMap(
        points: [for (final p in view.points) _asTrackPoint(trip.id, p)],
        follow: true,
        height: 320,
        emptyMessage: 'No location received yet',
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TripInfoRow(
              label: current ? 'Current position' : 'Last known position',
              value: trip.hasLocation
                  ? '${trip.lastLat!.toStringAsFixed(5)}, '
                        '${trip.lastLng!.toStringAsFixed(5)}'
                  : '—',
            ),
            TripInfoRow(
              label: 'Position recorded',
              value: positionAt == null
                  ? '—'
                  : '${TripFormat.formatClock(positionAt)} '
                        '(${TripFormat.formatAgo(positionAt, now)})',
            ),
            TripInfoRow(
              label: 'Last synchronised',
              value: synced == null
                  ? 'Not yet'
                  : '${TripFormat.formatClock(synced)} '
                        '(${TripFormat.formatAgo(synced, now)})',
            ),
            if (trip.lastSpeedMps != null)
              TripInfoRow(
                label: 'Speed',
                value: '${TripFormat.kmh(trip.lastSpeedMps!)} km/h',
              ),
            TripInfoRow(
              label: 'Started',
              value: TripFormat.formatDateTime(trip.startedAt),
            ),
          ],
        ),
      ),
    ];
  }

  static TrackPoint _asTrackPoint(String tripId, SharedPoint p) => TrackPoint(
    id: p.id,
    tripId: tripId,
    segment: 0,
    recordedAt: p.recordedAt,
    latitude: p.lat,
    longitude: p.lng,
    accuracyM: p.accuracyM ?? 0,
    speedMps: p.speedMps,
  );
}

class _AccessEnded extends StatelessWidget {
  const _AccessEnded({required this.access});

  final TripAccess access;

  @override
  Widget build(BuildContext context) => EmptyStateView(
    icon: access == TripAccess.ended
        ? Icons.flag_rounded
        : Icons.visibility_off_outlined,
    title: switch (access) {
      TripAccess.ended => 'Trip ended',
      TripAccess.unlinked => 'No longer family',
      TripAccess.none => 'Not shared with you',
      _ => 'Sharing stopped',
    },
    message: switch (access) {
      TripAccess.ended =>
        'The traveller ended this trip, so its location is no longer shared.',
      TripAccess.unlinked =>
        'The family link was removed, so this trip is no longer shared '
            'with you.',
      TripAccess.none => 'This trip is not shared with you.',
      _ => 'The traveller stopped sharing this trip with you.',
    },
  );
}

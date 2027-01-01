import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/speed_gauge.dart';
import '../../../../core/widgets/stat_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../family/presentation/widgets/trip_sharing_card.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/track_point.dart';
import '../../domain/tracking/trip_format.dart';
import '../../trips_di.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';

/// Whether Android battery optimisation leaves the tracker alone.
final _batteryUnrestrictedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(trackingServiceProvider).canRunUnrestricted(),
);

/// Live trip: the route recorded so far on OpenStreetMap, current speed,
/// distance, moving time and the latest GPS fix, with End. A trip
/// found paused starts recording again as soon as location can be used.
///
/// Everything shown comes from the local database written by the background
/// tracker, so the screen is identical after the app was closed and reopened.
class YatriLiveTripScreen extends ConsumerStatefulWidget {
  const YatriLiveTripScreen({super.key});

  @override
  ConsumerState<YatriLiveTripScreen> createState() =>
      _YatriLiveTripScreenState();
}

class _YatriLiveTripScreenState extends ConsumerState<YatriLiveTripScreen>
    with SubmitStateMixin {
  /// Tried once per visit; after a failure the Resume button is there.
  bool _autoResumed = false;

  /// Checking the position and saving the end of the trip.
  bool _ending = false;

  void _autoResume(RecordedTrip? trip) {
    // Watched before the checks, so allowing location later resumes too.
    final access = ref.watch(locationAccessProvider);
    final canUseLocation =
        access.hasValue && !access.isLoading && access.value == null;
    if (_autoResumed || trip?.phase != TripPhase.paused || !canUseLocation) {
      return;
    }
    _autoResumed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resume(trip!);
    });
  }

  Future<void> _resume(RecordedTrip trip) async {
    await submit(
      () => ref.read(tripTrackingCoordinatorProvider).resume(trip.id),
    );
    ref.invalidate(locationAccessProvider);
  }

  Future<void> _end(RecordedTrip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: const Text('End this trip?'),
        content: Text(
          'Recording stops and the trip is saved to My trips.',
          style: AppTheme.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep recording'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('End trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    var ended = false;
    setState(() => _ending = true);
    await submit(() async {
      final coordinator = ref.read(tripTrackingCoordinatorProvider);
      // Recording goes on until the answer is known.
      var arrived = await coordinator.hasArrived(trip);
      if (arrived == null && mounted) arrived = await _askArrived(trip);
      if (arrived == null) return;
      await coordinator.end(trip.id, arrived: arrived);
      ended = true;
    });
    if (!mounted) return;
    setState(() => _ending = false);
    if (ended) context.go(AppRoutes.yatriTripDetail(trip.id));
  }

  /// Null when closed without an answer: the trip then keeps recording.
  Future<bool?> _askArrived(RecordedTrip trip) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.white,
      title: Text('Did you reach ${trip.destinationLabel}?'),
      content: Text(
        'GPS could not confirm where you are now.',
        style: AppTheme.body,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('No, I stopped earlier'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Yes, I arrived'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(currentTripProvider);
    _autoResume(current.value);
    return switch (current) {
      AsyncValue(:final value?) => _LiveTripBody(
        trip: value,
        isSubmitting: isSubmitting,
        isEnding: _ending,
        submitError: submitError,
        onResume: () => _resume(value),
        onEnd: () => _end(value),
      ),
      AsyncValue(hasValue: true) => const _NoTripView(),
      AsyncError(:final error) => ErrorStateView(
        failure: ErrorMapper.map(error),
        onRetry: () => ref.invalidate(currentTripProvider),
      ),
      _ => const LoadingStateView(),
    };
  }
}

class _LiveTripBody extends ConsumerWidget {
  const _LiveTripBody({
    required this.trip,
    required this.isSubmitting,
    required this.isEnding,
    required this.submitError,
    required this.onResume,
    required this.onEnd,
  });

  final RecordedTrip trip;
  final bool isSubmitting;
  final bool isEnding;
  final String? submitError;
  final VoidCallback onResume;
  final VoidCallback onEnd;

  /// A speed older than this is not "current" any more.
  static const _speedFreshness = Duration(seconds: 30);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points =
        ref.watch(tripPointsProvider(trip.id)).value ?? const <TrackPoint>[];
    final now = ref.watch(clockTickProvider).value ?? DateTime.now().toUtc();
    final tracker = ref.watch(trackerStatusProvider);
    final access = ref.watch(locationAccessProvider).value;
    final unrestricted = ref.watch(_batteryUnrestrictedProvider).value ?? true;
    final last = points.isEmpty ? null : points.last;
    final recording = trip.phase == TripPhase.recording;
    final (people: sharedWith, :canAdd) = watchTripSharing(ref, trip);

    final speed =
        recording &&
            last?.speedMps != null &&
            now.difference(last!.recordedAt) < _speedFreshness
        ? TripFormat.kmh(last.speedMps!)
        : 0;

    final notices = <Widget>[
      if (trip.phase == TripPhase.paused &&
          trip.pauseReason == PauseReason.permissionRevoked)
        const NoticeBanner(
          tone: NoticeTone.error,
          icon: Icons.location_disabled_rounded,
          message:
              'Recording stopped because location permission was turned off. '
              'Allow location, then tap Resume.',
        ),
      if (trip.phase == TripPhase.paused &&
          trip.pauseReason == PauseReason.locationOff)
        const NoticeBanner(
          tone: NoticeTone.error,
          icon: Icons.location_off_rounded,
          message:
              'Recording stopped because location was off. Turn it on, then '
              'tap Resume.',
        ),
      if (recording && tracker.locationOff)
        NoticeBanner(
          icon: Icons.location_off_rounded,
          message: 'Location is off. Turn it on to keep recording.',
          actionLabel: 'Turn on',
          onAction: () => ref
              .read(locationServiceProvider)
              .openSettingsFor(LocationAccessProblem.serviceDisabled),
        ),
      if (access != null && !(recording && tracker.locationOff))
        LocationProblemNotice(problem: access),
      if (recording && !unrestricted)
        NoticeBanner(
          tone: NoticeTone.info,
          icon: Icons.battery_alert_rounded,
          message:
              'For reliable recording with the screen off, let Yatra Bharosa '
              'run without battery restrictions.',
          actionLabel: 'Allow',
          onAction: () async {
            await ref.read(trackingServiceProvider).openBatterySettings();
            ref.invalidate(_batteryUnrestrictedProvider);
          },
        ),
      if (last != null && last.isMock)
        const NoticeBanner(
          tone: NoticeTone.info,
          icon: Icons.developer_mode_rounded,
          message: 'Positions are coming from a mock-location app.',
        ),
    ];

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
                child: Text('To ${trip.destinationLabel}', style: AppTheme.h1),
              ),
              const SizedBox(width: 8),
              TripPhaseChip(trip: trip),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'From ${trip.originLabel} · started '
            '${TripFormat.formatDateTime(trip.startedAt)}',
            style: AppTheme.body,
          ),
          for (final notice in notices) ...[const SizedBox(height: 10), notice],
          const SizedBox(height: AppTheme.blockGap),
          TripRouteMap(
            points: points,
            follow: true,
            emptyMessage: recording
                ? 'Waiting for the first GPS fix…\nStay outdoors or near a window.'
                : 'No GPS points recorded yet.',
          ),
          const SizedBox(height: AppTheme.blockGap),
          AppCard(
            mode: AppMode.yatri,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            child: Center(child: SpeedGauge(speedKmh: speed)),
          ),
          const SizedBox(height: AppTheme.blockGap),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Travelled',
                  value: TripFormat.formatDistance(trip.distanceMeters),
                ),
              ),
              const SizedBox(width: AppTheme.blockGap),
              Expanded(
                child: StatCard(
                  label: 'Moving time',
                  value: TripFormat.formatDuration(trip.movingDuration(now)),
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
                if (trip.planned.distanceMeters case final distance?)
                  TripInfoRow(
                    label: 'Planned route',
                    value: [
                      TripFormat.formatDistance(distance),
                      if (trip.planned.duration case final time?)
                        TripFormat.formatDuration(time),
                    ].join(' · '),
                  ),
                TripInfoRow(
                  label: 'Last GPS fix',
                  value: last == null
                      ? 'None yet'
                      : '${TripFormat.formatAgo(last.recordedAt, now)} · '
                            '±${last.accuracyM.round()} m',
                ),
                TripInfoRow(
                  label: 'Position',
                  value: last == null
                      ? '—'
                      : '${last.latitude.toStringAsFixed(5)}, '
                            '${last.longitude.toStringAsFixed(5)}',
                ),
                TripInfoRow(
                  label: 'Average speed',
                  value: '${trip.averageSpeedKmh(now).toStringAsFixed(1)} km/h',
                ),
                TripInfoRow(
                  label: 'Points saved',
                  value: '${trip.pointCount} on this phone',
                ),
              ],
            ),
          ),
          if (sharedWith != null) ...[
            const SizedBox(height: AppTheme.blockGap),
            TripSharedWithCard(people: sharedWith),
          ],
          FormErrorBanner(submitError),
          const SizedBox(height: AppTheme.blockGap),
          if (!recording) ...[
            PrimaryButton(
              label: 'Resume recording',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: isSubmitting ? null : onResume,
            ),
            const SizedBox(height: 10),
          ],
          if (canAdd) ...[
            ShareWithFamilyButton(trip: trip),
            const SizedBox(height: 10),
          ],
          PrimaryButton(
            label: isEnding ? 'Ending trip…' : 'End trip',
            variant: PrimaryButtonVariant.filledNavy,
            onPressed: isSubmitting ? null : onEnd,
          ),
        ],
      ),
    );
  }
}

class _NoTripView extends StatelessWidget {
  const _NoTripView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppTheme.screenHorizontalPadding),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const EmptyStateView(
            title: 'No trip in progress',
            message: 'Start a trip to record your route with GPS.',
            icon: Icons.route_rounded,
          ),
          PrimaryButton(
            label: 'Plan a trip',
            variant: PrimaryButtonVariant.filledTeal,
            onPressed: () => context.go(AppRoutes.yatri),
          ),
        ],
      ),
    );
  }
}

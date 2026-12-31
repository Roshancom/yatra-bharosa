import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/dashed_border.dart';
import '../../../../core/widgets/mode_switch.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/error_reporter.dart';
import '../../../../core/presentation/submit_mixin.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../family/domain/entities/family_member.dart';
import '../../../family/family_di.dart';
import '../../../family/presentation/controllers/family_controllers.dart';
import '../../../family/presentation/widgets/sharing_widgets.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/entities/road_route.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../domain/entities/planned_route.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/planning/same_place.dart';
import '../../trips_di.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';
import '../controllers/trip_planning_controllers.dart';
import '../widgets/route_preview.dart';
import 'place_picker_screen.dart';
import '../../../../app/router/app_routes.dart';

/// Screen 3: Yatri Start travel — origin/destination, Abhibhavak selection,
/// and Start (which asks for location permission and starts GPS recording).
class YatriStartTravelScreen extends ConsumerStatefulWidget {
  const YatriStartTravelScreen({super.key});

  @override
  ConsumerState<YatriStartTravelScreen> createState() =>
      _YatriStartTravelScreenState();
}

class _YatriStartTravelScreenState extends ConsumerState<YatriStartTravelScreen>
    with SubmitStateMixin {
  /// How long Start waits for a route that is still loading. The trip can
  /// start without it.
  static const _routeWait = Duration(seconds: 5);

  Future<PlannedRoute> _plan(Place origin, Place destination) async {
    final from = origin.point;
    final to = destination.point;
    RoadRoute? route;
    if (from != null && to != null) {
      try {
        route = await ref
            .read(plannedRouteProvider((from: from, to: to)).future)
            .timeout(_routeWait);
      } catch (_) {
        // The route preview already shows why there is no route.
      }
    }
    return PlannedRoute(
      origin: from,
      destination: to,
      distanceMeters: route?.distanceMeters,
      duration: route?.duration,
    );
  }

  Future<void> _start({
    required Place origin,
    required Place destination,
  }) async {
    // Only people still in the family list (the server checks this too).
    final family = {
      for (final g in ref.read(myGuardiansProvider).value ?? <FamilyMember>[])
        g.userId,
    };
    final shareWith = ref.read(selectedGuardiansProvider).intersection(family);
    RecordedTrip? started;
    final ok = await submit(() async {
      final planned = await _plan(origin, destination);
      if (!mounted) return;
      started = await ref
          .read(tripTrackingCoordinatorProvider)
          .start(
            originLabel: origin.name,
            destinationLabel: destination.name,
            planned: planned,
            shareWith: shareWith,
          );
    });
    if (!mounted) return;
    // A permission prompt may have changed what location access looks like.
    ref.invalidate(locationAccessProvider);
    final trip = started;
    if (!ok || trip == null) return;

    // Sharing finishes after this screen is gone, so take what it needs now.
    final messenger = ScaffoldMessenger.of(context);
    final sync = ref.read(tripShareSyncProvider);
    final selection = ref.read(selectedGuardiansProvider.notifier);
    final reporter = ref.read(errorReporterProvider);
    context.go(AppRoutes.yatriLive);
    if (shareWith.isEmpty) return;
    // Recording has started; sharing needs the server and is optional, so a
    // failure here leaves the trip recording and can be repeated from Live
    // trip, where the same people are preselected.
    try {
      await sync.startSharing(trip, shareWith);
    } catch (error, stack) {
      reporter.report(error, stack, context: 'share trip at start');
      final reason = switch (ErrorMapper.map(error)) {
        NetworkFailure() => 'No internet connection.',
        final failure => failure.userMessage,
      };
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
            'Trip is recording, but sharing failed: $reason You can share it '
            'from the trip screen.',
          ),
        ),
      );
      return;
    }
    selection.clear();
    messenger.showSnackBar(
      SnackBar(content: Text('Trip shared with ${shareWith.length}.')),
    );
  }

  Future<void> _pickOrigin() async {
    final place = await PlacePickerScreen.open(
      context,
      title: 'Choose starting place',
      initial: ref.read(selectedOriginProvider),
      other: ref.read(selectedDestinationProvider),
      allowNameOnly: false,
    );
    if (place != null && mounted) {
      ref.read(selectedOriginProvider.notifier).setOrigin(place);
    }
  }

  Future<void> _pickDestination() async {
    final place = await PlacePickerScreen.open(
      context,
      title: 'Choose destination',
      initial: ref.read(selectedDestinationProvider),
      other: ref.read(selectedOriginProvider),
    );
    if (place != null && mounted) {
      ref.read(selectedDestinationProvider.notifier).setDestination(place);
    }
  }

  /// The route map once both places are chosen, or what is still missing.
  Widget? _routeSection(Place? origin, Place? destination) {
    if (origin == null) return null;
    if (origin.point == null) {
      // Only a name (such as the profile's city): family would not see where
      // the trip starts.
      return NoticeBanner(
        icon: Icons.map_outlined,
        message: 'Choose "${origin.name}" on the map before you start.',
        actionLabel: 'Choose',
        onAction: _pickOrigin,
      );
    }
    if (destination == null) return null;
    if (isSamePlace(origin, destination)) {
      return const NoticeBanner(
        tone: NoticeTone.error,
        message:
            'From and Destination are the same place. Choose a different one.',
      );
    }
    final from = origin.point;
    final to = destination.point;
    if (from != null && to != null) return RoutePreview(from: from, to: to);
    return NoticeBanner(
      tone: NoticeTone.info,
      icon: Icons.map_outlined,
      message: 'Choose "${destination.name}" on the map to see the route.',
      actionLabel: 'Choose',
      onAction: _pickDestination,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appModeProvider);
    final origin = ref.watch(selectedOriginProvider);
    final destination = ref.watch(selectedDestinationProvider);
    final guardians = ref.watch(myGuardiansProvider);
    final selectedIds = ref.watch(selectedGuardiansProvider);

    final currentTrip = ref.watch(currentTripProvider).value;
    // Sharing is optional: a trip records with or without family.
    final canStart =
        currentTrip == null &&
        origin != null &&
        origin.point != null &&
        destination != null &&
        !isSamePlace(origin, destination);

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
                context.go(AppRoutes.abhibhavak);
              }
            },
          ),
          const SizedBox(height: 14),
          Text('Where to?', style: AppTheme.h1),
          if (currentTrip != null) ...[
            const SizedBox(height: 12),
            NoticeBanner(
              tone: NoticeTone.info,
              icon: Icons.route_rounded,
              message:
                  'Your trip to ${currentTrip.destinationLabel} is '
                  '${currentTrip.phase == TripPhase.paused ? 'paused' : 'being recorded'}.',
              actionLabel: 'Open',
              onAction: () => context.go(AppRoutes.yatriLive),
            ),
          ],
          const SizedBox(height: 12),
          _RouteInputCard(
            originLabel: origin?.name ?? '',
            destination: destination?.name ?? '',
            onOriginTap: _pickOrigin,
            onDestinationTap: _pickDestination,
          ),
          if (_routeSection(origin, destination) case final section?) ...[
            const SizedBox(height: AppTheme.blockGap),
            section,
          ],
          const SizedBox(height: 16),
          Text(
            'Share this trip with (optional)'.toUpperCase(),
            style: AppTheme.labelUppercase,
          ),
          const SizedBox(height: 10),
          ...switch (guardians) {
            AsyncData(:final value) when value.isEmpty => [
              Text(
                'No family members yet. Invite someone so they can follow '
                'your trips when you share them.',
                style: AppTheme.body,
              ),
            ],
            AsyncData(:final value) => [
              GuardianChooser(
                guardians: value,
                selected: selectedIds.intersection({
                  for (final FamilyMember g in value) g.userId,
                }),
                onToggle: ref.read(selectedGuardiansProvider.notifier).toggle,
              ),
            ],
            AsyncError() => [
              Text(
                'Family list unavailable (offline?). You can still start '
                'and share the trip later from the trip screen.',
                style: AppTheme.body,
              ),
            ],
            _ => [Text('Loading family…', style: AppTheme.body)],
          },
          const SizedBox(height: 12),
          _DashedAddButton(
            label: '+ Invite a family member',
            onTap: () => context.push(AppRoutes.family),
          ),
          // Location problems get the notice below, with the fixing action.
          FormErrorBanner(
            submitFailure is LocationAccessFailure ? null : submitError,
          ),
          if (submitFailure case LocationAccessFailure(:final problem)) ...[
            const SizedBox(height: 10),
            LocationProblemNotice(problem: problem),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: isSubmitting ? 'Starting…' : 'Start travel',
            variant: PrimaryButtonVariant.filledTeal,
            onPressed: canStart && !isSubmitting
                ? () => _start(origin: origin, destination: destination)
                : null,
          ),
        ],
      ),
    );
  }
}

class _RouteInputCard extends StatelessWidget {
  const _RouteInputCard({
    required this.originLabel,
    required this.destination,
    required this.onOriginTap,
    required this.onDestinationTap,
  });

  final String originLabel;
  final String destination;
  final VoidCallback onOriginTap;
  final VoidCallback onDestinationTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      mode: AppMode.yatri,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 11,
                      height: 11,
                      decoration: const BoxDecoration(
                        color: AppColors.navy,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                          3,
                          (_) => Container(
                            width: 2.5,
                            height: 2.5,
                            decoration: const BoxDecoration(
                              color: AppColors.avatarMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 11,
                      height: 11,
                      decoration: const BoxDecoration(
                        color: AppColors.teal,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onOriginTap,
                        child: Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(
                            minHeight: AppTheme.minTapTarget,
                          ),
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('FROM', style: AppTheme.labelUppercase),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      originLabel.isEmpty
                                          ? 'Choose starting place'
                                          : originLabel,
                                      style: GoogleFonts.inter(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: originLabel.isEmpty
                                            ? AppColors.mutedText
                                            : AppColors.text,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.edit_location_alt_outlined,
                                    size: 16,
                                    color: AppColors.mutedText,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onDestinationTap,
                        child: Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(
                            minHeight: AppTheme.minTapTarget,
                          ),
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DESTINATION',
                                style: AppTheme.labelUppercase,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      destination.isEmpty
                                          ? 'Choose destination'
                                          : destination,
                                      style: GoogleFonts.inter(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: destination.isEmpty
                                            ? AppColors.mutedText
                                            : AppColors.text,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.search_rounded,
                                    size: 16,
                                    color: AppColors.mutedText,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedAddButton extends StatelessWidget {
  const _DashedAddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const DashedBorderPainter(
        color: AppColors.teal,
        strokeWidth: 1.4,
        dashLength: 4,
        gapLength: 3,
        radius: AppTheme.buttonRadius,
      ),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
          child: Container(
            width: double.infinity,
            height: 48,
            alignment: Alignment.center,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.tealDarkText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

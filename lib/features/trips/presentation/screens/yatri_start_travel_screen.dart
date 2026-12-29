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
import '../../../../core/presentation/submit_mixin.dart';
import '../../domain/tracking/trip_format.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../family/domain/entities/family_member.dart';
import '../../../family/family_di.dart';
import '../../../family/presentation/controllers/family_controllers.dart';
import '../../../family/presentation/widgets/sharing_widgets.dart';
import '../../../places/domain/entities/nepal_destination.dart';
import '../../../places/places_di.dart';
import '../../../settings/presentation/app_mode_controller.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/route_checkpoint.dart';
import '../../trips_di.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';
import '../controllers/trip_planning_controllers.dart';
import '../widgets/interactive_nepal_map.dart';
import '../../../../app/router/app_routes.dart';

/// Screen 3: Yatri Start travel — origin/destination, the traveller's current
/// GPS position, Abhibhavak selection, and Start (which asks for location
/// permission and starts GPS recording).
class YatriStartTravelScreen extends ConsumerStatefulWidget {
  const YatriStartTravelScreen({super.key});

  @override
  ConsumerState<YatriStartTravelScreen> createState() =>
      _YatriStartTravelScreenState();
}

class _YatriStartTravelScreenState extends ConsumerState<YatriStartTravelScreen>
    with SubmitStateMixin {
  MapSelectionTarget _mapTarget = MapSelectionTarget.destination;

  Future<void> _start({
    required String origin,
    required String destination,
  }) async {
    // Only people still in the family list (the server checks this too).
    final family = {
      for (final g in ref.read(myGuardiansProvider).value ?? <FamilyMember>[])
        g.userId,
    };
    final shareWith = ref.read(selectedGuardiansProvider).intersection(family);
    RecordedTrip? trip;
    final ok = await submit(() async {
      trip = await ref
          .read(tripTrackingCoordinatorProvider)
          .start(originLabel: origin, destinationLabel: destination);
    });
    // A permission prompt may have changed what location access looks like.
    ref.invalidate(locationAccessProvider);
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.go(AppRoutes.yatriLive);
    if (shareWith.isEmpty || trip == null) return;
    // Recording has started; sharing needs the server and is optional, so a
    // failure here leaves the trip recording and is retried from Live trip.
    try {
      await ref.read(tripShareSyncProvider).startSharing(trip!, shareWith);
      ref.read(selectedGuardiansProvider.notifier).clear();
      messenger.showSnackBar(
        SnackBar(content: Text('Trip shared with ${shareWith.length}.')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Trip is recording, but sharing failed: '
            '${ErrorMapper.map(error).userMessage} You can share it from the '
            'trip screen.',
          ),
        ),
      );
    }
  }

  Future<void> _pickPlace({
    required String title,
    required String currentPlace,
    required ValueChanged<String> onSelected,
  }) async {
    final places = ref.read(placeRepositoryProvider).getDestinations();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _PlaceSearchSheet(
        title: title,
        initialQuery: currentPlace,
        places: places,
      ),
    );
    if (chosen != null) {
      onSelected(chosen);
    }
  }

  void _onMapPlaceSelected(String city) {
    if (_mapTarget == MapSelectionTarget.origin) {
      ref.read(selectedOriginProvider.notifier).setOrigin(city);
      setState(() => _mapTarget = MapSelectionTarget.destination);
    } else {
      ref.read(selectedDestinationProvider.notifier).setDestination(city);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appModeProvider);
    final originCity = ref.watch(selectedOriginProvider);
    final destination = ref.watch(selectedDestinationProvider);
    final guardians = ref.watch(myGuardiansProvider);
    final selectedIds = ref.watch(selectedGuardiansProvider);
    final places = ref.read(placeRepositoryProvider).getDestinations();

    final currentTrip = ref.watch(currentTripProvider).value;
    // Sharing is optional: a trip records with or without family.
    final canStart =
        currentTrip == null &&
        originCity.trim().isNotEmpty &&
        destination.trim().isNotEmpty;
    final previewCheckpoints = destination.trim().isEmpty
        ? const <RouteCheckpoint>[]
        : ref
              .read(tripRepositoryProvider)
              .buildCheckpoints(
                origin: originCity,
                destination: destination,
                totalDistanceKm: 200,
                travelledKm: 0,
              );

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
          const _CurrentLocationCard(),
          const SizedBox(height: AppTheme.blockGap),
          _RouteInputCard(
            originLabel: originCity.isEmpty
                ? 'Choose starting place'
                : originCity,
            destination: destination,
            checkpointsSummary: previewCheckpoints.isEmpty
                ? null
                : previewCheckpoints.map((c) => c.name).join(' → '),
            onOriginTap: () {
              setState(() => _mapTarget = MapSelectionTarget.origin);
              _pickPlace(
                title: 'Select starting place',
                currentPlace: originCity,
                onSelected: (city) =>
                    ref.read(selectedOriginProvider.notifier).setOrigin(city),
              );
            },
            onDestinationTap: () {
              setState(() => _mapTarget = MapSelectionTarget.destination);
              _pickPlace(
                title: 'Select destination',
                currentPlace: destination,
                onSelected: (city) => ref
                    .read(selectedDestinationProvider.notifier)
                    .setDestination(city),
              );
            },
          ),
          const SizedBox(height: AppTheme.blockGap),
          InteractiveNepalMap(
            places: places,
            origin: originCity,
            destination: destination,
            activeTarget: _mapTarget,
            onTargetChanged: (nextTarget) =>
                setState(() => _mapTarget = nextTarget),
            onPlaceSelected: _onMapPlaceSelected,
          ),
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
                ? () => _start(origin: originCity, destination: destination)
                : null,
          ),
        ],
      ),
    );
  }
}

/// The traveller's real GPS position, or what stops the app from reading it.
class _CurrentLocationCard extends ConsumerWidget {
  const _CurrentLocationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fix = ref.watch(currentFixProvider);
    final Widget detail = switch (fix) {
      AsyncData(:final value) => Text(
        '${value.latitude.toStringAsFixed(5)}, '
        '${value.longitude.toStringAsFixed(5)} · ±${value.accuracyM.round()} m '
        '· ${TripFormat.formatClock(value.recordedAt)}',
        style: AppTheme.bodyPrimary,
      ),
      AsyncError(error: LocationAccessFailure(:final problem)) =>
        LocationProblemNotice(problem: problem),
      AsyncError() => Text(
        'No GPS fix yet. Move outdoors or near a window and refresh.',
        style: AppTheme.body,
      ),
      _ => Text('Finding your location…', style: AppTheme.body),
    };
    return AppCard(
      mode: AppMode.yatri,
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        children: [
          const Icon(Icons.my_location_rounded, color: AppColors.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('YOUR LOCATION', style: AppTheme.labelUppercase),
                const SizedBox(height: 4),
                detail,
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh location',
            onPressed: fix.isLoading
                ? null
                : () {
                    ref.invalidate(locationAccessProvider);
                    ref.invalidate(currentFixProvider);
                  },
            icon: const Icon(Icons.refresh_rounded, color: AppColors.navy),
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
    this.checkpointsSummary,
  });

  final String originLabel;
  final String destination;
  final VoidCallback onOriginTap;
  final VoidCallback onDestinationTap;
  final String? checkpointsSummary;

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
                                      originLabel,
                                      style: GoogleFonts.inter(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.text,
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
                                          ? 'Search destination city'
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
          if (checkpointsSummary != null) ...[
            const SizedBox(height: 8),
            Text(
              'Route: $checkpointsSummary',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.mutedText,
              ),
            ),
          ],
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

class _PlaceSearchSheet extends StatefulWidget {
  const _PlaceSearchSheet({
    required this.title,
    required this.initialQuery,
    required this.places,
  });

  final String title;
  final String initialQuery;
  final List<NepalDestination> places;

  @override
  State<_PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends State<_PlaceSearchSheet> {
  late final TextEditingController _searchController;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.places.where((d) {
      if (_query.isEmpty) return true;
      return d.city.toLowerCase().contains(_query.toLowerCase()) ||
          d.checkpoints.any(
            (cp) => cp.toLowerCase().contains(_query.toLowerCase()),
          );
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.screenHorizontalPadding,
        20,
        AppTheme.screenHorizontalPadding,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: AppTheme.h1),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            autofocus: true,
            onChanged: (value) => setState(() => _query = value.trim()),
            decoration: const InputDecoration(
              hintText: 'Search main city or highway stop',
              prefixIcon: Icon(Icons.search, color: AppColors.mutedText),
            ),
          ),
          const SizedBox(height: 12),
          if (_query.isEmpty) ...[
            Text('MAIN PLACES', style: AppTheme.labelUppercase),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final place in widget.places.take(6))
                  ActionChip(
                    label: Text(place.city),
                    backgroundColor:
                        place.city.toLowerCase() ==
                            widget.initialQuery.toLowerCase()
                        ? AppColors.tealLight
                        : AppColors.cardTint,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                    side: BorderSide.none,
                    onPressed: () => Navigator.of(context).pop(place.city),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: filtered.length + (_query.isNotEmpty ? 1 : 0),
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index < filtered.length) {
                  final place = filtered[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      place.city,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    subtitle: Text(
                      place.distanceFromKathmanduKm == 0
                          ? 'Capital hub · ${place.checkpoints.join(' · ')}'
                          : '${place.distanceFromKathmanduKm} km from Kathmandu · ${place.checkpoints.join(' → ')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.body,
                    ),
                    onTap: () => Navigator.of(context).pop(place.city),
                  );
                }
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Use "$_query"',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tealDarkText,
                    ),
                  ),
                  onTap: () => Navigator.of(context).pop(_query),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/dashed_border.dart';
import '../../core/widgets/interactive_nepal_map.dart';
import '../../core/widgets/mode_switch.dart';
import '../../core/widgets/person_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/app_providers.dart';
import '../../data/models.dart';

/// Screen 3: Yatri Start travel — origin/destination search, mini map, guardian selection.
class YatriStartTravelScreen extends ConsumerStatefulWidget {
  const YatriStartTravelScreen({super.key});

  @override
  ConsumerState<YatriStartTravelScreen> createState() =>
      _YatriStartTravelScreenState();
}

class _YatriStartTravelScreenState
    extends ConsumerState<YatriStartTravelScreen> {
  MapSelectionTarget _mapTarget = MapSelectionTarget.destination;

  Future<void> _pickPlace({
    required String title,
    required String currentPlace,
    required ValueChanged<String> onSelected,
  }) async {
    final places = ref.read(tripRepositoryProvider).getDestinations();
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

  Future<void> _addByPhone() async {
    final result =
        await showDialog<({String name, String phone, String relation})>(
      context: context,
      builder: (context) => const _AddGuardianDialog(),
    );
    if (result != null) {
      ref.read(guardiansProvider.notifier).addGuardian(
            name: result.name,
            phoneNumber: result.phone,
            relation: result.relation,
          );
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
    final guardians = ref.watch(guardiansProvider);
    final selectedIds = ref.watch(selectedGuardianIdsProvider);
    final places = ref.read(tripRepositoryProvider).getDestinations();

    final canStart = originCity.trim().isNotEmpty &&
        destination.trim().isNotEmpty &&
        selectedIds.isNotEmpty;
    final previewCheckpoints = destination.trim().isEmpty
        ? const <RouteCheckpoint>[]
        : ref.read(tripRepositoryProvider).buildCheckpoints(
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
                context.go('/abhibhavak');
              }
            },
          ),
          const SizedBox(height: 14),
          Text('Where to?', style: AppTheme.h1),
          const SizedBox(height: 12),
          _RouteInputCard(
            originLabel: 'My location, $originCity',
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
            'Choose Abhibhavak for this trip'.toUpperCase(),
            style: AppTheme.labelUppercase,
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < guardians.length; i++) ...[
            PersonTile(
              name: guardians[i].name,
              subtitle: guardians[i].relation,
              avatarColor: guardians[i].avatarColor,
              isSelected: selectedIds.contains(guardians[i].id),
              trailingText:
                  selectedIds.contains(guardians[i].id) ? 'Added' : 'Add',
              onTap: () {
                ref
                    .read(selectedGuardianIdsProvider.notifier)
                    .toggle(guardians[i].id);
              },
            ),
            if (i < guardians.length - 1) const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),
          _DashedAddButton(
            label: '+ Add by phone number',
            onTap: _addByPhone,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Start travel',
            variant: PrimaryButtonVariant.filledTeal,
            onPressed: canStart
                ? () {
                    final chosenGuardians = guardians
                        .where((g) => selectedIds.contains(g.id))
                        .toList();
                    ref.read(activeTripProvider.notifier).startTrip(
                          origin: originCity,
                          destination: destination,
                          guardians: chosenGuardians,
                        );
                    context.go('/yatri/live');
                  }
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
                              Text('DESTINATION',
                                  style: AppTheme.labelUppercase),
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
  const _DashedAddButton({
    required this.label,
    required this.onTap,
  });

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

class _AddGuardianDialog extends StatefulWidget {
  const _AddGuardianDialog();

  @override
  State<_AddGuardianDialog> createState() => _AddGuardianDialogState();
}

class _AddGuardianDialogState extends State<_AddGuardianDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _relationController = TextEditingController(text: 'Family');

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      title: Text(
        'Add Abhibhavak',
        style: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(hintText: 'Name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: '+977 98XXXXXXXX'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter a phone number'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _relationController,
              decoration: const InputDecoration(hintText: 'Relation'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              color: AppColors.mutedText,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.teal,
            foregroundColor: AppColors.white,
            elevation: 0,
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                name: _nameController.text.trim(),
                phone: _phoneController.text.trim(),
                relation: _relationController.text.trim(),
              ));
            }
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

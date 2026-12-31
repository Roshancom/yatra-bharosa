import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/map/map_pin.dart';
import '../../../../core/map/osm_map_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../places/domain/entities/nepal_region.dart';
import '../../../places/domain/entities/place.dart';
import '../../domain/planning/same_place.dart';
import '../../trips_di.dart';
import '../controllers/place_picker_controller.dart';
import '../controllers/trip_tracking_controllers.dart';
import '../widgets/recorded_trip_widgets.dart';

/// Full-screen map for choosing the start or destination: search, tap the map,
/// drag it under the pin, or use the phone's position. Pops with the confirmed
/// [Place], or null when closed.
class PlacePickerScreen extends ConsumerStatefulWidget {
  const PlacePickerScreen({
    super.key,
    required this.title,
    this.initial,
    this.other,
    this.allowNameOnly = true,
  });

  final String title;
  final Place? initial;

  /// The other end of the trip, which must be a different place.
  final Place? other;

  /// Whether a typed name without a map position may be chosen while search
  /// is unavailable.
  final bool allowNameOnly;

  static Future<Place?> open(
    BuildContext context, {
    required String title,
    Place? initial,
    Place? other,
    bool allowNameOnly = true,
  }) => Navigator.of(context, rootNavigator: true).push<Place>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PlacePickerScreen(
        title: title,
        initial: initial,
        other: other,
        allowNameOnly: allowNameOnly,
      ),
    ),
  );

  @override
  ConsumerState<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends ConsumerState<PlacePickerScreen> {
  static const _placeZoom = 15.0;

  final _map = MapController();
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();

  PlacePickerController get _picker =>
      ref.read(placePickerProvider(widget.initial).notifier);

  @override
  void initState() {
    super.initState();
    // Only the name is known (profile city): look it up right away.
    final initial = widget.initial;
    if (initial != null && initial.point == null) {
      _searchText.text = initial.name;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _picker.search(initial.name);
      });
    }
  }

  @override
  void dispose() {
    _map.dispose();
    _searchText.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _searchText.clear();
    _searchFocus.unfocus();
    _picker.closeSearch();
  }

  void _moveMap(GeoPoint point, {double? zoom}) =>
      _map.move(OsmMapView.toLatLng(point), zoom ?? _map.camera.zoom);

  void _selectResult(Place place) {
    _searchText.clear();
    _searchFocus.unfocus();
    _picker.selectResult(place);
    if (place.point case final point?) _moveMap(point, zoom: _placeZoom);
  }

  void _tapMap(GeoPoint point) {
    _searchFocus.unfocus();
    _picker.movePin(point);
    _moveMap(point);
  }

  Future<void> _useCurrentLocation() async {
    _closeSearch();
    final point = await _picker.useCurrentLocation();
    if (point != null && mounted) _moveMap(point, zoom: _placeZoom);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(placePickerProvider(widget.initial));
    final initialPoint = widget.initial?.point;
    final results = state.results;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                key: const Key('place-search'),
                controller: _searchText,
                focusNode: _searchFocus,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onChanged: _picker.search,
                decoration: InputDecoration(
                  hintText: 'Search for a place',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.mutedText,
                  ),
                  suffixIcon: state.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded),
                          color: AppColors.mutedText,
                          onPressed: _closeSearch,
                        ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  OsmMapView(
                    controller: _map,
                    initialCenter: initialPoint ?? NepalRegion.center,
                    initialZoom: _placeZoom,
                    fitPoints: initialPoint == null
                        ? const [NepalRegion.southWest, NepalRegion.northEast]
                        : null,
                    onTap: _tapMap,
                    onUserMove: _picker.movePin,
                  ),
                  // The pin's tip marks the exact centre of the map.
                  Center(
                    child: IgnorePointer(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: MapPin.heightFor(44)),
                        child: const MapPin(),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 34,
                    child: _CurrentLocationButton(
                      busy: state.locating,
                      onPressed: _useCurrentLocation,
                    ),
                  ),
                  if (results != null)
                    Positioned.fill(
                      child: ColoredBox(
                        color: AppColors.white,
                        child: _SearchResults(
                          query: state.query,
                          results: results,
                          onSelected: _selectResult,
                          onRetry: _picker.retrySearch,
                          onUseName: widget.allowNameOnly
                              ? (name) =>
                                    Navigator.of(context).pop(Place(name: name))
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Leave the room to the map and suggestions while typing, and
            // some of it on low (landscape) screens.
            if (results == null && !keyboardOpen)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.45,
                ),
                child: SingleChildScrollView(
                  child: _SelectionPanel(
                    state: state,
                    other: widget.other,
                    onAllowLocation: _useCurrentLocation,
                    onConfirm: (place) => Navigator.of(context).pop(place),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CurrentLocationButton extends StatelessWidget {
  const _CurrentLocationButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
    onPressed: busy ? null : onPressed,
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.navy,
      disabledBackgroundColor: AppColors.white,
      disabledForegroundColor: AppColors.mutedText,
      elevation: 3,
      minimumSize: const Size(0, AppTheme.inputHeight),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
      ),
      textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    icon: busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : const Icon(Icons.my_location_rounded, color: AppColors.teal),
    label: Text(busy ? 'Finding you…' : 'Use my current location'),
  );
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.results,
    required this.onSelected,
    required this.onRetry,
    required this.onUseName,
  });

  final String query;
  final AsyncValue<List<Place>> results;
  final ValueChanged<Place> onSelected;
  final VoidCallback onRetry;

  /// Continue with only the typed name when search cannot be reached, so a
  /// trip can still be planned offline. Null when a map position is needed.
  final ValueChanged<String>? onUseName;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.fromLTRB(16, 8, 16, 16);
    return switch (results) {
      AsyncData(:final value) when value.isEmpty => SingleChildScrollView(
        padding: padding,
        child: NoticeBanner(
          icon: Icons.search_off_rounded,
          message:
              'No places found for "$query". Check the spelling, or clear '
              'the search and tap the map.',
        ),
      ),
      AsyncData(:final value) => ListView.separated(
        padding: padding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: value.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) => _PlaceTile(
          icon: Icons.place_outlined,
          title: value[i].name,
          subtitle: value[i].address,
          onTap: () => onSelected(value[i]),
        ),
      ),
      AsyncError(:final error) => ListView(
        padding: padding,
        children: [
          NoticeBanner(
            tone: NoticeTone.error,
            message:
                'Search is not available. '
                '${ErrorMapper.map(error).userMessage}',
            actionLabel: 'Retry',
            onAction: onRetry,
          ),
          const SizedBox(height: 8),
          if (onUseName case final useName?)
            _PlaceTile(
              icon: Icons.edit_location_alt_outlined,
              title: 'Use "$query"',
              subtitle: 'Name only, without a map or route',
              onTap: () => useName(query),
            )
          else
            Text(
              'You can still clear the search and tap your starting place on '
              'the map.',
              style: AppTheme.body,
            ),
        ],
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.all(28),
          child: CircularProgressIndicator(),
        ),
      ),
    };
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.teal),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.body,
            ),
      onTap: onTap,
    ),
  );
}

/// What is under the pin, any problem, and Confirm.
class _SelectionPanel extends ConsumerWidget {
  const _SelectionPanel({
    required this.state,
    required this.other,
    required this.onAllowLocation,
    required this.onConfirm,
  });

  final PlacePickerState state;
  final Place? other;
  final VoidCallback onAllowLocation;
  final ValueChanged<Place> onConfirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = state.place;
    final same = place != null && other != null && isSamePlace(place, other!);
    final notice = same
        ? const NoticeBanner(
            tone: NoticeTone.error,
            message:
                'From and Destination are the same place. Choose a '
                'different one.',
          )
        : _locationNotice(ref) ??
              (state.addressUnavailable
                  ? const NoticeBanner(
                      message:
                          'The address could not be looked up. You can still '
                          'use this position.',
                    )
                  : null);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.resolving)
            Row(
              children: [
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Text('Finding the address…', style: AppTheme.body),
              ],
            )
          else if (place == null)
            Text(
              'Search, tap the map, or drag it to put the pin on your place.',
              style: AppTheme.body,
            )
          else ...[
            Text(
              place.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
            if (place.address.isNotEmpty)
              Text(
                place.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body,
              ),
          ],
          if (notice != null) ...[const SizedBox(height: 10), notice],
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Confirm',
            variant: PrimaryButtonVariant.filledTeal,
            onPressed: place == null || same || state.locating
                ? null
                : () => onConfirm(place),
          ),
        ],
      ),
    );
  }

  Widget? _locationNotice(WidgetRef ref) {
    const otherwise = 'You can still search or tap the map.';
    if (state.noFix) {
      return const NoticeBanner(
        icon: Icons.location_off_rounded,
        message: 'Your position could not be found. $otherwise',
      );
    }
    final problem = state.locationProblem;
    if (problem == null) return null;
    void openSettings() =>
        ref.read(locationAccessProvider.notifier).openSettings(problem);
    final (message, label, action) = switch (problem) {
      LocationAccessProblem.denied => (
        'Location access was not allowed.',
        'Allow',
        onAllowLocation,
      ),
      LocationAccessProblem.approximateOnly => (
        'Precise location is off.',
        'Allow',
        onAllowLocation,
      ),
      LocationAccessProblem.deniedForever
          when !ref.watch(locationServiceProvider).canOpenSettings =>
        ('Location is blocked for this site.', 'Try again', onAllowLocation),
      LocationAccessProblem.deniedForever => (
        'Location access is blocked.',
        'Settings',
        openSettings,
      ),
      LocationAccessProblem.serviceDisabled => (
        'Location is turned off.',
        'Turn on',
        openSettings,
      ),
    };
    return NoticeBanner(
      icon: Icons.location_off_rounded,
      message: '$message $otherwise',
      actionLabel: label,
      onAction: action,
    );
  }
}

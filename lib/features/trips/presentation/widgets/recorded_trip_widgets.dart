import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/map/map_pin.dart';
import '../../../../core/map/osm_map_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/entities/recorded_trip.dart';
import '../../domain/entities/track_point.dart';
import '../../trips_di.dart';
import '../controllers/trip_tracking_controllers.dart';

/// OpenStreetMap with a recorded route: one line per recording segment (no
/// line is drawn across a pause), a start dot and the latest position.
///
/// With [follow] the camera keeps the latest point in view (live trip);
/// otherwise it frames the whole route (trip detail). Before the first GPS
/// point there is nothing to centre on, so a placeholder is shown instead of
/// a map at an invented location.
///
/// [plannedFrom], [plannedTo] and [plannedRoad] add the planned route under
/// the recorded one; the map then starts by showing all of it.
class TripRouteMap extends StatefulWidget {
  const TripRouteMap({
    super.key,
    required this.points,
    this.follow = false,
    this.height = 260,
    this.emptyMessage = 'Waiting for the first GPS fix…',
    this.plannedFrom,
    this.plannedTo,
    this.plannedRoad = const [],
  });

  final List<TrackPoint> points;
  final bool follow;
  final double height;
  final String emptyMessage;
  final GeoPoint? plannedFrom;
  final GeoPoint? plannedTo;
  final List<GeoPoint> plannedRoad;

  List<GeoPoint> get _planned => [?plannedFrom, ?plannedTo, ...plannedRoad];

  @override
  State<TripRouteMap> createState() => _TripRouteMapState();
}

class _TripRouteMapState extends State<TripRouteMap> {
  final _controller = MapController();
  bool _ready = false;

  @override
  void didUpdateWidget(covariant TripRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final last = widget.points.isEmpty ? null : widget.points.last;
    final previous = oldWidget.points.isEmpty ? null : oldWidget.points.last;
    if (!_ready) return;
    if (widget.plannedRoad.length != oldWidget.plannedRoad.length) {
      // The road arrives after the map; it can leave the box framed so far.
      final all = _all;
      if (all.toSet().length > 1) _controller.fitCamera(OsmMapView.fitTo(all));
    } else if (widget.follow && last != null && last.id != previous?.id) {
      _controller.move(_toLatLng(last), _controller.camera.zoom);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<GeoPoint> get _all => [
    ...widget._planned,
    for (final p in widget.points) _geo(p),
  ];

  static GeoPoint _geo(TrackPoint p) => GeoPoint(p.latitude, p.longitude);
  static LatLng _toLatLng(TrackPoint p) => OsmMapView.toLatLng(_geo(p));

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final radius = BorderRadius.circular(AppTheme.cardRadius);
    if (points.isEmpty && widget._planned.isEmpty) {
      return Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.cardTint,
          borderRadius: radius,
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.satellite_alt_rounded,
              color: AppColors.mutedText,
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              widget.emptyMessage,
              textAlign: TextAlign.center,
              style: AppTheme.body,
            ),
          ],
        ),
      );
    }

    final segments = <int, List<TrackPoint>>{};
    for (final p in points) {
      (segments[p.segment] ??= []).add(p);
    }
    final last = points.lastOrNull;
    final from = widget.plannedFrom;
    final to = widget.plannedTo;

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: widget.height,
        child: OsmMapView(
          controller: _controller,
          initialCenter: last == null ? widget._planned.first : _geo(last),
          initialZoom: 16,
          fitPoints: widget.follow && widget._planned.isEmpty ? null : _all,
          onMapReady: () => _ready = true,
          layers: [
            PolylineLayer(
              polylines: [
                if (widget.plannedRoad.length > 1)
                  Polyline(
                    points: [
                      for (final p in widget.plannedRoad)
                        OsmMapView.toLatLng(p),
                    ],
                    strokeWidth: 4,
                    color: AppColors.avatarMuted,
                  ),
                for (final segment in segments.values)
                  if (segment.length > 1)
                    Polyline(
                      points: [for (final p in segment) _toLatLng(p)],
                      strokeWidth: 4.5,
                      color: AppColors.teal,
                      borderStrokeWidth: 1.5,
                      borderColor: AppColors.white,
                    ),
              ],
            ),
            MarkerLayer(
              markers: [
                if (from != null)
                  Marker(
                    point: OsmMapView.toLatLng(from),
                    width: 22,
                    height: 22,
                    child: Semantics(
                      label: 'From',
                      child: const _Dot(color: AppColors.navy, size: 18),
                    ),
                  ),
                if (to != null)
                  Marker(
                    point: OsmMapView.toLatLng(to),
                    width: 40,
                    height: MapPin.heightFor(40),
                    alignment: Alignment.topCenter,
                    child: Semantics(
                      label: 'Destination',
                      child: const MapPin(size: 40),
                    ),
                  ),
                if (last != null) ...[
                  Marker(
                    point: _toLatLng(points.first),
                    width: 16,
                    height: 16,
                    child: const _Dot(color: AppColors.navy, size: 12),
                  ),
                  Marker(
                    point: _toLatLng(last),
                    width: 28,
                    height: 28,
                    child: Semantics(
                      label: widget.follow
                          ? 'Latest position'
                          : 'End of the recorded route',
                      child: const _Dot(color: AppColors.teal, size: 20),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
        ),
      ),
    );
  }
}

enum NoticeTone { warning, error, info }

/// Inline notice with an optional action, for location and tracker problems.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.message,
    this.tone = NoticeTone.warning,
    this.icon = Icons.info_outline_rounded,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final NoticeTone tone;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      NoticeTone.warning => (AppColors.warningBg, AppColors.warning),
      NoticeTone.error => (AppColors.redBg, AppColors.red),
      NoticeTone.info => (AppColors.tealLight, AppColors.tealDarkText),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.inputRadius),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How to undo a location block in a browser.
const browserLocationBlockedMessage =
    'Location is blocked for this site. Click the icon next to the web '
    'address, allow Location, then try again.';

/// Explains a [LocationAccessProblem] and offers the one action that fixes it.
class LocationProblemNotice extends ConsumerWidget {
  const LocationProblemNotice({super.key, required this.problem});

  final LocationAccessProblem problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.read(locationAccessProvider.notifier);
    // Browsers have no settings screen a page could open.
    if (!ref.watch(locationServiceProvider).canOpenSettings &&
        problem == LocationAccessProblem.deniedForever) {
      return NoticeBanner(
        message: browserLocationBlockedMessage,
        icon: Icons.location_off_rounded,
        actionLabel: 'Try again',
        onAction: () => access.request(),
      );
    }
    final (label, action) = switch (problem) {
      LocationAccessProblem.denied ||
      LocationAccessProblem.approximateOnly => ('Allow', access.request),
      LocationAccessProblem.deniedForever => (
        'Settings',
        () => access.openSettings(problem),
      ),
      LocationAccessProblem.serviceDisabled => (
        'Turn on',
        () => access.openSettings(problem),
      ),
    };
    return NoticeBanner(
      message: LocationAccessFailure(problem).userMessage,
      icon: Icons.location_off_rounded,
      actionLabel: label,
      onAction: () => action(),
    );
  }
}

/// Recording / Paused / Completed chip.
class TripPhaseChip extends StatelessWidget {
  const TripPhaseChip({super.key, required this.trip});

  final RecordedTrip trip;

  @override
  Widget build(BuildContext context) {
    return switch (trip.phase) {
      TripPhase.recording => const StatusChip(
        label: 'Recording',
        tone: StatusChipTone.live,
      ),
      TripPhase.paused => const StatusChip(
        label: 'Paused',
        tone: StatusChipTone.warning,
      ),
      TripPhase.completed when trip.isIncomplete => const StatusChip(
        label: 'Incomplete',
        tone: StatusChipTone.warning,
      ),
      TripPhase.completed => const StatusChip(
        label: 'Completed',
        tone: StatusChipTone.scheduled,
      ),
    };
  }
}

/// Small label/value line used under the trip stats.
class TripInfoRow extends StatelessWidget {
  const TripInfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 118, child: Text(label, style: AppTheme.body)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

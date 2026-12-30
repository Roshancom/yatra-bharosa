import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/map/map_pin.dart';
import '../../../../core/map/osm_map_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/tracking/trip_format.dart';
import '../controllers/trip_planning_controllers.dart';
import 'recorded_trip_widgets.dart';

/// Both chosen places on a map with the road route between them, its length
/// and estimated driving time.
class RoutePreview extends ConsumerWidget {
  const RoutePreview({super.key, required this.from, required this.to});

  final GeoPoint from;
  final GeoPoint to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = plannedRouteProvider((from: from, to: to));
    final result = ref.watch(provider);
    final route = result.value;

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.inputRadius),
            child: SizedBox(
              height: 260,
              child: _RouteMap(
                from: from,
                to: to,
                route: route?.points ?? const [],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (result.isLoading)
            Row(
              children: [
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Finding the road route…', style: AppTheme.body),
                ),
              ],
            )
          else if (result.hasError)
            NoticeBanner(
              tone: NoticeTone.error,
              message:
                  'Could not load the route. '
                  '${ErrorMapper.map(result.error!).userMessage}',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(provider),
            )
          else if (route == null)
            const NoticeBanner(
              message:
                  'No road route found between these places. Try a point '
                  'closer to a road.',
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    icon: Icons.route_rounded,
                    label: 'DISTANCE',
                    value: TripFormat.formatDistance(route.distanceMeters),
                  ),
                ),
                Expanded(
                  child: _Stat(
                    icon: Icons.schedule_rounded,
                    label: 'ESTIMATED TIME',
                    value: TripFormat.formatDuration(route.duration),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Driving time without stops, traffic or road closures. Hill '
              'roads often take longer.',
              style: AppTheme.body.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.teal, size: 22),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTheme.labelUppercase.copyWith(fontSize: 11)),
            Text(value, style: AppTheme.bigNumber.copyWith(fontSize: 18)),
          ],
        ),
      ),
    ],
  );
}

class _RouteMap extends StatefulWidget {
  const _RouteMap({required this.from, required this.to, required this.route});

  final GeoPoint from;
  final GeoPoint to;
  final List<GeoPoint> route;

  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> {
  final _controller = MapController();
  bool _ready = false;

  /// The road can leave the box between the two places, so frame all of it.
  List<GeoPoint> get _framed => [widget.from, widget.to, ...widget.route];

  @override
  void didUpdateWidget(covariant _RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready &&
        (widget.from != oldWidget.from ||
            widget.to != oldWidget.to ||
            !identical(widget.route, oldWidget.route))) {
      _controller.fitCamera(OsmMapView.fitTo(_framed));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OsmMapView(
    controller: _controller,
    initialCenter: widget.from,
    fitPoints: _framed,
    onMapReady: () => _ready = true,
    // One finger scrolls the page; two fingers or a double tap zoom the map.
    interactionFlags:
        InteractiveFlag.pinchZoom |
        InteractiveFlag.pinchMove |
        InteractiveFlag.doubleTapZoom,
    layers: [
      if (widget.route.length > 1)
        PolylineLayer(
          polylines: [
            Polyline(
              points: [for (final p in widget.route) OsmMapView.toLatLng(p)],
              strokeWidth: 4.5,
              color: AppColors.teal,
              borderStrokeWidth: 1.5,
              borderColor: AppColors.white,
            ),
          ],
        ),
      MarkerLayer(
        markers: [
          Marker(
            point: OsmMapView.toLatLng(widget.from),
            width: 22,
            height: 22,
            child: Semantics(
              label: 'Start',
              child: Container(
                key: const Key('route-from-marker'),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.navy, width: 6),
                ),
              ),
            ),
          ),
          Marker(
            point: OsmMapView.toLatLng(widget.to),
            width: 40,
            height: MapPin.heightFor(40),
            alignment: Alignment.topCenter,
            child: Semantics(
              label: 'Destination',
              child: const MapPin(key: Key('route-to-marker'), size: 40),
            ),
          ),
        ],
      ),
    ],
  );
}

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/geo_point.dart';
import '../theme/app_colors.dart';
import 'map_tile_config.dart';

/// Base OpenStreetMap view used by trip and guardian map screens.
///
/// Callers pass domain [GeoPoint]s; conversion to `latlong2` happens here so
/// map package types stay inside `core/map`. Feature screens add markers and
/// polylines through [layers]. Used by the recorded-trip screens; the
/// custom-painted `RouteMap` remains the schematic for the demo screens.
class OsmMapView extends ConsumerWidget {
  const OsmMapView({
    super.key,
    required this.initialCenter,
    this.initialZoom = 8,
    this.fitPoints,
    this.layers = const [],
    this.controller,
    this.showTiles = true,
    this.onMapReady,
  });

  final GeoPoint initialCenter;
  final double initialZoom;

  /// When given (two or more points), the camera starts framing all of them
  /// instead of [initialCenter]/[initialZoom].
  final List<GeoPoint>? fitPoints;

  /// Called once the map can be moved through [controller].
  final VoidCallback? onMapReady;

  /// Extra flutter_map layers (markers, polylines) drawn above the tiles.
  final List<Widget> layers;
  final MapController? controller;

  /// Disable network tiles (tests, or when offline and showing only overlays).
  final bool showTiles;

  static LatLng toLatLng(GeoPoint p) => LatLng(p.latitude, p.longitude);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(mapTileConfigProvider);
    final tiles = showTiles && ref.watch(mapTilesEnabledProvider);
    final fit = fitPoints;
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: toLatLng(initialCenter),
        initialZoom: initialZoom,
        initialCameraFit: fit != null && fit.toSet().length >= 2
            ? CameraFit.coordinates(
                coordinates: [for (final p in fit) toLatLng(p)],
                padding: const EdgeInsets.all(36),
                maxZoom: 17,
              )
            : null,
        onMapReady: onMapReady,
        maxZoom: config.maxNativeZoom.toDouble(),
        backgroundColor: AppColors.cardTint,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        if (tiles)
          TileLayer(
            urlTemplate: config.urlTemplate,
            userAgentPackageName: config.userAgentPackageName,
            maxNativeZoom: config.maxNativeZoom,
          ),
        ...layers,
        // OSM requires visible attribution; keep it permanently on screen.
        SimpleAttributionLayer.singleLink(text: '© ${config.attribution}'),
      ],
    );
  }
}

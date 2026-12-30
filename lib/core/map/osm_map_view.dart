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
    this.onTap,
    this.onUserMove,
    this.interactionFlags = InteractiveFlag.all & ~InteractiveFlag.rotate,
  });

  final GeoPoint initialCenter;
  final double initialZoom;

  /// When given (two or more points), the camera starts framing all of them
  /// instead of [initialCenter]/[initialZoom].
  final List<GeoPoint>? fitPoints;

  /// Called once the map can be moved through [controller].
  final VoidCallback? onMapReady;

  /// Called with the tapped position.
  final ValueChanged<GeoPoint>? onTap;

  /// Called with the new centre while the user (not [controller]) moves the
  /// map.
  final ValueChanged<GeoPoint>? onUserMove;

  /// Allowed gestures, as `InteractiveFlag`s.
  final int interactionFlags;

  /// Extra flutter_map layers (markers, polylines) drawn above the tiles.
  final List<Widget> layers;
  final MapController? controller;

  /// Disable network tiles (tests, or when offline and showing only overlays).
  final bool showTiles;

  static LatLng toLatLng(GeoPoint p) => LatLng(p.latitude, p.longitude);

  /// The camera position that shows all of [points].
  static CameraFit fitTo(List<GeoPoint> points) => CameraFit.coordinates(
    coordinates: [for (final p in points) toLatLng(p)],
    padding: const EdgeInsets.all(36),
    maxZoom: 17,
  );

  /// The world repeats sideways, so a longitude can leave -180..180.
  static GeoPoint toGeoPoint(LatLng p) => GeoPoint(
    p.latitude.clamp(-90.0, 90.0),
    p.longitude >= -180 && p.longitude <= 180
        ? p.longitude
        : (p.longitude + 180) % 360 - 180,
  );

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
            ? fitTo(fit)
            : null,
        onMapReady: onMapReady,
        onTap: onTap == null ? null : (_, p) => onTap!(toGeoPoint(p)),
        onPositionChanged: onUserMove == null
            ? null
            : (camera, hasGesture) {
                if (hasGesture) onUserMove!(toGeoPoint(camera.center));
              },
        maxZoom: config.maxNativeZoom.toDouble(),
        backgroundColor: AppColors.cardTint,
        interactionOptions: InteractionOptions(flags: interactionFlags),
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

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_env.dart';

/// Tile source settings for OpenStreetMap-based maps.
///
/// The public OSM tile servers require a meaningful User-Agent (sent by
/// flutter_map from [userAgentPackageName]), visible attribution, and forbid
/// bulk/offline prefetching. Swap [urlTemplate] via `OSM_TILE_URL` to use a
/// commercial or self-hosted provider without code changes.
final class MapTileConfig {
  const MapTileConfig({
    required this.urlTemplate,
    required this.userAgentPackageName,
    this.attribution = 'OpenStreetMap contributors',
    this.maxNativeZoom = 19,
  });

  factory MapTileConfig.fromEnv(AppEnv env) => MapTileConfig(
    urlTemplate: env.osmTileUrlTemplate,
    userAgentPackageName: env.osmUserAgentPackageName,
  );

  final String urlTemplate;
  final String userAgentPackageName;
  final String attribution;
  final int maxNativeZoom;
}

final mapTileConfigProvider = Provider<MapTileConfig>(
  (ref) => MapTileConfig.fromEnv(ref.watch(appEnvProvider)),
);

/// False disables network tiles everywhere (widget tests; overlays still
/// draw). The app never sets it.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/core/domain/geo_point.dart';
import 'package:yatra_bharosa/core/map/map_tile_config.dart';
import 'package:yatra_bharosa/core/map/osm_map_view.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(preloadTestFonts);

  test('MapTileConfig follows the environment', () {
    final config = MapTileConfig.fromEnv(
      AppEnv.parse(const {
        'OSM_TILE_URL': 'https://tiles.example.com/{z}/{x}/{y}.png',
        'OSM_USER_AGENT_PACKAGE': 'com.example.test',
      }),
    );
    expect(config.urlTemplate, 'https://tiles.example.com/{z}/{x}/{y}.png');
    expect(config.userAgentPackageName, 'com.example.test');
  });

  testWidgets('OsmMapView renders the map with OSM attribution', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appEnvProvider.overrideWithValue(AppEnv.parse(const {}))],
        child: const MaterialApp(
          home: Scaffold(
            body: OsmMapView(
              // Arbitrary test coordinate; production centres come from data.
              initialCenter: GeoPoint(0, 0),
              showTiles: false,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(TileLayer), findsNothing);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
  });
}

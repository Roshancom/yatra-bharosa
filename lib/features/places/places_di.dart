import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_env.dart';
import '../../core/di/demo_binding.dart';
import '../../core/network/json_http_client.dart';
import 'data/demo/demo_place_repository.dart';
import 'data/remote/osrm_route_repository.dart';
import 'data/remote/photon_place_search_repository.dart';
import 'domain/repositories/place_repository.dart';
import 'domain/repositories/place_search_repository.dart';
import 'domain/repositories/route_repository.dart';

/// Place search and address lookup (real in every flavour).
final placeSearchRepositoryProvider = Provider<PlaceSearchRepository>(
  (ref) => PhotonPlaceSearchRepository(
    ref.watch(jsonHttpClientProvider),
    baseUrl: ref.watch(appEnvProvider).photonUrl,
  ),
);

/// Road routes (real in every flavour).
final routeRepositoryProvider = Provider<RouteRepository>(
  (ref) => OsrmRouteRepository(
    ref.watch(jsonHttpClientProvider),
    baseUrl: ref.watch(appEnvProvider).osrmUrl,
  ),
);

/// Demo city list, still used by the demo trip repository.
final placeRepositoryProvider = Provider<PlaceRepository>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Places',
    phase: 'P5',
    demo: DemoPlaceRepository.new,
  ),
);

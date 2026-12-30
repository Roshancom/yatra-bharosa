import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../auth/presentation/controllers/session_controller.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/entities/road_route.dart';
import '../../../places/places_di.dart';

/// Selected origin on Start Travel. Defaults to the profile's city, known by
/// name only until the traveller confirms it on the map.
class SelectedOriginNotifier extends Notifier<Place?> {
  @override
  Place? build() {
    final city = ref.watch(
      userProfileProvider.select((profile) => profile?.city.trim() ?? ''),
    );
    return city.isEmpty ? null : Place(name: city);
  }

  void setOrigin(Place place) => state = place;
}

final selectedOriginProvider = NotifierProvider<SelectedOriginNotifier, Place?>(
  SelectedOriginNotifier.new,
);

/// Selected destination on Start Travel; the traveller always chooses it.
class SelectedDestinationNotifier extends Notifier<Place?> {
  @override
  Place? build() => null;

  void setDestination(Place place) => state = place;
}

final selectedDestinationProvider =
    NotifierProvider<SelectedDestinationNotifier, Place?>(
      SelectedDestinationNotifier.new,
    );

typedef RouteEnds = ({GeoPoint from, GeoPoint to});

/// The road route between two points; null when no road connects them. A
/// failure is retried by the user, not automatically.
final plannedRouteProvider = FutureProvider.autoDispose
    .family<RoadRoute?, RouteEnds>(
      (ref, ends) =>
          ref.watch(routeRepositoryProvider).drivingRoute(ends.from, ends.to),
      retry: (_, _) => null,
    );

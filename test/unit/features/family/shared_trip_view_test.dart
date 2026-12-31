import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/presentation/controllers/session_controller.dart';
import 'package:yatra_bharosa/features/family/domain/entities/shared_trip.dart';
import 'package:yatra_bharosa/features/family/domain/repositories/shared_trip_repository.dart';
import 'package:yatra_bharosa/features/family/family_di.dart';
import 'package:yatra_bharosa/features/family/presentation/controllers/shared_trip_controllers.dart';

import '../../../fakes/fake_family.dart';

final _t0 = DateTime.utc(2026, 12, 22, 8);
const _tripId = 'trip-1';

SharedTrip _trip({bool active = true, DateTime? syncedAt, double lat = 27.7}) =>
    SharedTrip(
      id: _tripId,
      travellerId: 'sita',
      originLabel: 'Kathmandu',
      destinationLabel: 'Pokhara',
      status: active ? SharedTripStatus.active : SharedTripStatus.completed,
      pointCount: 2,
      startedAt: _t0,
      lastLat: lat,
      lastLng: 85.3,
      lastSyncedAt: syncedAt ?? _t0.add(const Duration(minutes: 5)),
      lastPointAt: _t0.add(const Duration(minutes: 5)),
    );

SharedPoint _point(String id, int minute) => SharedPoint(
  id: id,
  recordedAt: _t0.add(Duration(minutes: minute)),
  lat: 27.7,
  lng: 85.3,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSharedTripRepository server;
  late ProviderContainer container;

  setUp(() {
    server = FakeSharedTripRepository()
      ..trips[_tripId] = _trip()
      ..grants[_tripId] = TripShareGrant(tripId: _tripId, sharedAt: _t0)
      ..points[_tripId] = [_point('a', 1), _point('b', 2)];
    container = ProviderContainer.test(
      overrides: [
        sharedTripRepositoryProvider.overrideWithValue(server),
        authUserProvider.overrideWithValue(null),
      ],
    );
  });

  Future<SharedTripView> load() async {
    container.listen(sharedTripViewProvider(_tripId), (_, _) {});
    await pumpEventQueue();
    return container.read(sharedTripViewProvider(_tripId));
  }

  SharedTripView view() => container.read(sharedTripViewProvider(_tripId));

  test('loads the shared trip and goes live', () async {
    final v = await load();
    expect(v.access, TripAccess.granted);
    expect(v.trip!.lastLat, 27.7);
    expect([for (final p in v.points) p.id], ['a', 'b']);
    expect(v.connection, LiveConnection.live);
    expect(server.isWatching(_tripId), isTrue);
  });

  test('live points are merged once each, in recording order', () async {
    await load();
    server.push(_tripId, PointAdded(_point('d', 4)));
    server.push(_tripId, PointAdded(_point('c', 3)));
    server.push(_tripId, PointAdded(_point('d', 4)));
    server.push(_tripId, TripChanged(_trip(lat: 28.2)));
    await pumpEventQueue();
    expect([for (final p in view().points) p.id], ['a', 'b', 'c', 'd']);
    expect(view().trip!.lastLat, 28.2);
  });

  test(
    'when sharing stops, every location is dropped and live updates end',
    () async {
      await load();
      server.grants[_tripId] = TripShareGrant(
        tripId: _tripId,
        sharedAt: _t0,
        revokedAt: _t0.add(const Duration(hours: 1)),
        endReason: ShareEndReason.stopped,
      );
      server.push(_tripId, ShareChanged(server.grants[_tripId]!));
      await pumpEventQueue();

      expect(view().access, TripAccess.revoked);
      expect(view().trip, isNull);
      expect(view().points, isEmpty);
      expect(view().title, 'Kathmandu → Pokhara');
      expect(server.isWatching(_tripId), isFalse);

      // Later events are ignored.
      server.push(_tripId, PointAdded(_point('z', 9)));
      await pumpEventQueue();
      expect(view().points, isEmpty);
    },
  );

  test('a trip that ends while watched keeps its route, but live updates '
      'stop', () async {
    await load();
    server.points[_tripId]!.add(_point('last', 6));
    server.trips[_tripId] = _trip(active: false);
    server.push(_tripId, TripChanged(server.trips[_tripId]!));
    await pumpEventQueue();
    expect(view().access, TripAccess.granted);
    expect(view().trip!.isActive, isFalse);
    expect([for (final p in view().points) p.id], ['a', 'b', 'last']);
    expect(server.isWatching(_tripId), isFalse);
  });

  test('a past trip opens with its route and without live updates', () async {
    server.trips[_tripId] = _trip(active: false);
    final v = await load();
    expect(v.access, TripAccess.granted);
    expect(v.points, hasLength(2));
    expect(server.isWatching(_tripId), isFalse);

    // Reloading keeps the route; taking access away clears it.
    final notifier = container.read(sharedTripViewProvider(_tripId).notifier);
    await notifier.refresh();
    expect(view().points, hasLength(2));
    server.grants[_tripId] = TripShareGrant(
      tripId: _tripId,
      sharedAt: _t0,
      revokedAt: _t0,
      endReason: ShareEndReason.unlinked,
    );
    await notifier.refresh();
    expect(view().access, TripAccess.unlinked);
    expect(view().points, isEmpty);
  });

  test('a server that hides ended trips: the trip shows as ended', () async {
    server.trips[_tripId] = _trip(active: false);
    server.grants[_tripId] = TripShareGrant(
      tripId: _tripId,
      sharedAt: _t0,
      revokedAt: _t0,
      endReason: ShareEndReason.ended,
    );
    final v = await load();
    expect(v.access, TripAccess.ended);
    expect(v.points, isEmpty);
  });

  test('a removed family link shows as unlinked', () async {
    server.grants[_tripId] = TripShareGrant(
      tripId: _tripId,
      sharedAt: _t0,
      revokedAt: _t0,
      endReason: ShareEndReason.unlinked,
    );
    expect((await load()).access, TripAccess.unlinked);
  });

  test('a trip never shared with me is not shown', () async {
    server.grants.remove(_tripId);
    final v = await load();
    expect(v.access, TripAccess.none);
    expect(v.trip, isNull);
  });

  test('offline: the error is shown and earlier data kept', () async {
    await load();
    server.failWith = const NetworkFailure('offline');
    await container.read(sharedTripViewProvider(_tripId).notifier).refresh();
    expect(view().failure, isA<NetworkFailure>());
    expect(view().access, TripAccess.granted);
    expect(view().points, hasLength(2));

    server.failWith = null;
    await container.read(sharedTripViewProvider(_tripId).notifier).refresh();
    expect(view().failure, isNull);
  });

  test('reconnecting reloads what was missed', () async {
    await load();
    server.push(_tripId, const ConnectionChanged(LiveConnection.offline));
    await pumpEventQueue();
    expect(view().connection, LiveConnection.offline);
    server.points[_tripId]!.add(_point('missed', 3));
    server.push(_tripId, const ConnectionChanged(LiveConnection.live));
    await pumpEventQueue();
    expect(view().points.map((p) => p.id), contains('missed'));
  });

  test('freshness follows the last synchronised time', () {
    final synced = _t0.add(const Duration(minutes: 5));
    final v = SharedTripView(trip: _trip(syncedAt: synced));
    expect(
      v.freshnessAt(synced.add(const Duration(minutes: 1))),
      TravellerFreshness.current,
    );
    expect(
      v.freshnessAt(synced.add(const Duration(minutes: 5))),
      TravellerFreshness.delayed,
    );
    expect(
      v.freshnessAt(synced.add(const Duration(minutes: 30))),
      TravellerFreshness.stale,
    );
    expect(
      const SharedTripView().freshnessAt(synced),
      TravellerFreshness.unknown,
    );
  });
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/error_reporter.dart';
import '../../../auth/presentation/controllers/session_controller.dart';
import '../../domain/entities/family_member.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';
import '../../family_di.dart';
import 'family_controllers.dart';

/// A trip shared with me, with the traveller's display name.
typedef SharedTripItem = ({SharedTrip trip, TripShareGrant grant, String name});

/// The "Shared with you" list. A failed refresh keeps the earlier [items].
class SharedWithMe {
  const SharedWithMe({this.items, this.failure});

  /// Null until the first load succeeded.
  final List<SharedTripItem>? items;

  /// Why the last load failed; null when it succeeded.
  final AppFailure? failure;

  Iterable<SharedTripItem> get active =>
      (items ?? const []).where((i) => i.trip.isActive);
  Iterable<SharedTripItem> get past =>
      (items ?? const []).where((i) => !i.trip.isActive);
}

/// Every trip shared with the signed-in guardian: active first, then past,
/// newest first. Stays up to date by itself: Realtime changes, a reload every
/// [refetchEvery] in case Realtime missed one, and on app resume.
class SharedWithMeNotifier extends Notifier<SharedWithMe> {
  static const refetchEvery = Duration(seconds: 30);

  StreamSubscription<void>? _changes;
  Set<String>? _watchedTrips;
  Future<void>? _running;
  bool _again = false;

  /// Changes with every build (e.g. another account signed in), so a load
  /// started before cannot fill in its result afterwards.
  Object _session = Object();

  @override
  SharedWithMe build() {
    ref.watch(authUserProvider.select((user) => user?.id));
    _session = Object();
    _running = null;
    _again = false;
    // Keeps the names loaded while the list is on screen.
    ref.listen(familyMembersProvider, (_, _) {});
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refresh()),
    );
    final timer = Timer.periodic(refetchEvery, (_) => refresh());
    ref.onDispose(() {
      lifecycle.dispose();
      timer.cancel();
      unawaited(_changes?.cancel());
      _changes = null;
      _watchedTrips = null;
    });
    Future.microtask(refresh);
    return const SharedWithMe();
  }

  /// Reloads the list. A call during a load runs one more load after it, so
  /// a change that arrives meanwhile is never missed.
  Future<void> refresh() {
    if (!ref.mounted) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    final session = _session;
    return _running = _loop(session).whenComplete(() {
      if (identical(session, _session)) _running = null;
    });
  }

  /// Takes the trips of [travellerId] off the list at once, then reloads. A
  /// load that started before is dropped, so it cannot bring them back.
  void forget(String travellerId) {
    _session = Object();
    _running = null;
    _again = false;
    if (state.items case final items?) {
      state = SharedWithMe(
        items: [
          for (final i in items)
            if (i.trip.travellerId != travellerId) i,
        ],
        failure: state.failure,
      );
    }
    unawaited(refresh());
  }

  Future<void> _loop(Object session) async {
    bool current() => ref.mounted && identical(session, _session);
    do {
      _again = false;
      try {
        final shares = await ref
            .read(sharedTripRepositoryProvider)
            .sharedWithMe();
        if (!current()) return;
        final names = await _names({
          for (final s in shares) s.trip.travellerId,
        });
        if (!current()) return;
        final items = [
          for (final s in shares)
            (
              trip: s.trip,
              grant: s.grant,
              name: names[s.trip.travellerId] ?? 'Family member',
            ),
        ]..sort(_activeThenNewest);
        state = SharedWithMe(items: items);
        _watch({for (final i in state.active) i.trip.id});
      } catch (error, stack) {
        if (!current()) return;
        ref
            .read(errorReporterProvider)
            .report(error, stack, context: 'load trips shared with me');
        state = SharedWithMe(
          items: state.items,
          failure: ErrorMapper.map(error),
        );
      }
    } while (_again);
  }

  static int _activeThenNewest(SharedTripItem a, SharedTripItem b) {
    if (a.trip.isActive != b.trip.isActive) return a.trip.isActive ? -1 : 1;
    return b.trip.startedAt.compareTo(a.trip.startedAt);
  }

  /// Display names of [travellerIds]. A family member added since the names
  /// were loaded makes them load again. The trips never wait long for names.
  Future<Map<String, String>> _names(Set<String> travellerIds) async {
    Future<Map<String, String>> load() async => {
      for (final m
          in await ref
              .read(familyMembersProvider.future)
              .timeout(const Duration(seconds: 3)))
        if (m.role == FamilyRole.traveller) m.userId: m.name,
    };
    try {
      final names = await load();
      if (!ref.mounted || travellerIds.every(names.containsKey)) return names;
      ref.invalidate(familyMembersProvider);
      return await load();
    } on Object {
      return const {};
    }
  }

  void _watch(Set<String> activeTrips) {
    if (_watchedTrips != null && setEquals(_watchedTrips, activeTrips)) return;
    _watchedTrips = activeTrips;
    unawaited(_changes?.cancel());
    _changes = ref
        .read(sharedTripRepositoryProvider)
        .watchSharedWithMe(activeTrips)
        .listen((_) => unawaited(refresh()));
  }
}

final sharedWithMeProvider =
    NotifierProvider.autoDispose<SharedWithMeNotifier, SharedWithMe>(
      SharedWithMeNotifier.new,
    );

/// Links being removed, and links the server has removed.
typedef Unfollowed = ({Set<String> removing, Set<String> removed});

/// Stops following travellers. Not auto-disposed: a removal finishes even if
/// its screen closes.
class UnfollowNotifier extends Notifier<Unfollowed> {
  @override
  Unfollowed build() => (removing: const {}, removed: const {});

  /// Removes the link on the server, which also revokes every trip shared
  /// through it. Throws, and changes nothing here, when that fails.
  Future<void> unfollow(FamilyMember member) async {
    final link = member.linkId;
    if (state.removing.contains(link)) return;
    state = (removing: {...state.removing, link}, removed: state.removed);
    try {
      await ref
          .read(familyRepositoryProvider)
          .removeLink(link)
          .timeout(const Duration(seconds: 15));
      state = (removing: state.removing, removed: {...state.removed, link});
      if (ref.read(sharedWithMeProvider.exists)) {
        ref.read(sharedWithMeProvider.notifier).forget(member.userId);
      }
    } finally {
      state = (
        removing: {...state.removing}..remove(link),
        removed: state.removed,
      );
      // Also after a failure: the server may have done it although the answer
      // got lost, or the traveller may have ended the link first.
      ref.invalidate(familyMembersProvider);
    }
  }
}

final unfollowProvider = NotifierProvider<UnfollowNotifier, Unfollowed>(
  UnfollowNotifier.new,
);

/// Travellers I follow, whether or not they share a trip now. Null until the
/// family was loaded once; a failed reload keeps the earlier list.
final followingProvider = Provider.autoDispose<List<FamilyMember>?>((ref) {
  final removed = ref.watch(unfollowProvider.select((u) => u.removed));
  final all = ref.watch(familyMembersProvider).value;
  if (all == null) return null;
  return [
    for (final m in all)
      if (m.role == FamilyRole.traveller && !removed.contains(m.linkId)) m,
  ];
});

/// Whether the guardian may still see the trip.
enum TripAccess {
  loading,

  /// Shared with me: running, or over (its route stays readable).
  granted,

  /// The traveller stopped sharing.
  revoked,

  /// The family link was removed.
  unlinked,

  /// The trip ended and its server hides ended trips (servers before
  /// migration 20261230000000).
  ended,

  /// Not shared with me (or never existed).
  none,
}

/// How old the shown position is, judged by when the traveller's phone
/// *recorded* it (not when it reached the server: after a time offline the
/// phone uploads old points, and those must not look live).
enum TravellerFreshness { unknown, current, delayed, stale }

class SharedTripView {
  const SharedTripView({
    this.access = TripAccess.loading,
    this.title,
    this.trip,
    this.points = const [],
    this.connection = LiveConnection.connecting,
    this.failure,
    this.refreshedAt,
  });

  final TripAccess access;

  /// The trip's title, kept after access ends.
  final String? title;

  /// The trip with its latest position; null once access has ended (no
  /// location stays on screen after sharing ends).
  final SharedTrip? trip;
  final List<SharedPoint> points;
  final LiveConnection connection;

  /// Why the last load failed (e.g. offline); earlier data stays shown.
  final AppFailure? failure;
  final DateTime? refreshedAt;

  static const currentWithin = Duration(minutes: 2);
  static const delayedWithin = Duration(minutes: 10);

  /// When the shown position was recorded on the traveller's phone.
  DateTime? get positionAt => trip?.lastPointAt;

  TravellerFreshness freshnessAt(DateTime now) {
    final at = positionAt;
    if (at == null) return TravellerFreshness.unknown;
    final age = now.difference(at);
    if (age <= currentWithin) return TravellerFreshness.current;
    if (age <= delayedWithin) return TravellerFreshness.delayed;
    return TravellerFreshness.stale;
  }

  /// The phone is reachable again and uploading points it kept offline: the
  /// server heard from it just now, but the newest position is still old.
  bool isCatchingUpAt(DateTime now) {
    final synced = trip?.lastSyncedAt;
    return synced != null &&
        now.difference(synced) <= currentWithin &&
        freshnessAt(now) != TravellerFreshness.current;
  }

  SharedTripView copyWith({
    TripAccess? access,
    SharedTrip? trip,
    List<SharedPoint>? points,
    LiveConnection? connection,
    AppFailure? failure,
    bool clearFailure = false,
    DateTime? refreshedAt,
  }) => SharedTripView(
    access: access ?? this.access,
    title: trip?.title ?? title,
    trip: trip ?? this.trip,
    points: points ?? this.points,
    connection: connection ?? this.connection,
    failure: clearFailure ? null : (failure ?? this.failure),
    refreshedAt: refreshedAt ?? this.refreshedAt,
  );
}

/// View of one shared trip for a guardian. While it is active: a full load,
/// then Realtime changes, plus a full reload every [refetchEvery] and on app resume in case
/// Realtime missed something. A past trip is only reloaded (points sent
/// late, or access taken away). Everything stops as soon as access ends.
class SharedTripViewNotifier extends Notifier<SharedTripView> {
  SharedTripViewNotifier(this.tripId);

  final String tripId;

  static const refetchEvery = Duration(seconds: 60);

  /// Most points shown of a past trip, whose whole route is loaded once.
  static const pastRoutePoints = 10000;

  StreamSubscription<SharedTripEvent>? _events;
  Timer? _refetch;
  bool _loading = false;

  /// The past trip's point count when its route was last loaded.
  int? _pastPointCount;

  @override
  SharedTripView build() {
    ref.watch(authUserProvider.select((user) => user?.id));
    _pastPointCount = null;
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refresh()),
    );
    ref.onDispose(() {
      lifecycle.dispose();
      _stopLive();
    });
    Future.microtask(refresh);
    return const SharedTripView();
  }

  SharedTripRepository get _repo => ref.read(sharedTripRepositoryProvider);

  /// Reloads everything from the server.
  Future<void> refresh() async {
    if (_loading || !ref.mounted) return;
    _loading = true;
    try {
      final trip = await _repo.fetchTrip(tripId);
      if (!ref.mounted) return;
      if (trip == null) {
        await _accessEnded();
        return;
      }
      final List<SharedPoint> points;
      if (trip.isActive) {
        points = await _repo.fetchPoints(tripId);
      } else {
        _stopLive();
        points = _pastPointCount == trip.pointCount
            ? const []
            : await _repo.fetchPoints(tripId, limit: pastRoutePoints);
      }
      if (!ref.mounted) return;
      _pastPointCount = trip.isActive ? null : trip.pointCount;
      state = state.copyWith(
        access: TripAccess.granted,
        trip: trip,
        points: _merge(points, state.points),
        refreshedAt: DateTime.now(),
        clearFailure: true,
      );
      _refetch ??= Timer.periodic(refetchEvery, (_) => refresh());
      if (trip.isActive) _events ??= _repo.watch(tripId).listen(_onEvent);
    } catch (error) {
      if (ref.mounted) state = state.copyWith(failure: ErrorMapper.map(error));
      _refetch ??= Timer.periodic(refetchEvery, (_) => refresh());
    } finally {
      _loading = false;
    }
  }

  /// The trip is no longer visible to me: drop every location from memory
  /// and find out why from my share row (which holds no location).
  Future<void> _accessEnded() async {
    _stopLive();
    final title = state.title;
    state = SharedTripView(
      access: TripAccess.loading,
      title: title,
      connection: LiveConnection.offline,
    );
    TripShareGrant? grant;
    AppFailure? failure;
    try {
      grant = await _repo.fetchGrant(tripId);
    } catch (error) {
      failure = ErrorMapper.map(error);
    }
    if (!ref.mounted) return;
    final access = switch (grant) {
      null when failure != null => TripAccess.revoked,
      null => TripAccess.none,
      TripShareGrant(endReason: ShareEndReason.ended) => TripAccess.ended,
      TripShareGrant(endReason: ShareEndReason.unlinked) => TripAccess.unlinked,
      // Visible share but invisible trip: the trip has ended.
      TripShareGrant(isActive: true) => TripAccess.ended,
      _ => TripAccess.revoked,
    };
    state = SharedTripView(
      access: access,
      title: title,
      connection: LiveConnection.offline,
    );
  }

  void _stopLive() {
    _refetch?.cancel();
    _refetch = null;
    unawaited(_events?.cancel());
    _events = null;
  }

  void _onEvent(SharedTripEvent event) {
    if (!ref.mounted || state.access != TripAccess.granted) return;
    switch (event) {
      case ConnectionChanged(:final connection):
        final wasOffline = state.connection == LiveConnection.offline;
        state = state.copyWith(connection: connection);
        // Catch up on what was missed while disconnected.
        if (wasOffline && connection == LiveConnection.live) {
          unawaited(refresh());
        }
      case TripChanged(:final trip):
        state = state.copyWith(trip: trip);
        // Just ended: stop following and load the complete route.
        if (!trip.isActive) unawaited(refresh());
      case PointAdded(:final point):
        state = state.copyWith(points: _merge([point], state.points));
      case ShareChanged(:final grant):
        if (!grant.isActive) {
          unawaited(_accessEnded());
        }
    }
  }

  /// Union by id, in recording order (uploads may arrive out of order).
  static List<SharedPoint> _merge(
    List<SharedPoint> incoming,
    List<SharedPoint> existing,
  ) {
    final byId = {for (final p in existing) p.id: p};
    for (final p in incoming) {
      byId[p.id] = p;
    }
    return byId.values.toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
  }
}

final sharedTripViewProvider = NotifierProvider.autoDispose
    .family<SharedTripViewNotifier, SharedTripView, String>(
      SharedTripViewNotifier.new,
    );

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../auth/presentation/controllers/session_controller.dart';
import '../../domain/entities/family_member.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';
import '../../family_di.dart';
import 'family_controllers.dart';

/// A trip shared with me, with the traveller's display name.
typedef SharedTripItem = ({SharedTrip trip, TripShareGrant grant, String name});

/// Trips currently shared with the signed-in guardian.
final sharedWithMeProvider = FutureProvider.autoDispose<List<SharedTripItem>>((
  ref,
) async {
  ref.watch(authUserProvider.select((user) => user?.id));
  final shares = await ref.watch(sharedTripRepositoryProvider).sharedWithMe();
  final names = await _travellerNames(ref);
  return [
    for (final s in shares)
      (
        trip: s.trip,
        grant: s.grant,
        name: names[s.trip.travellerId] ?? 'Family member',
      ),
  ];
});

Future<Map<String, String>> _travellerNames(Ref ref) async {
  try {
    final members = await ref.watch(familyMembersProvider.future);
    return {
      for (final m in members)
        if (m.role == FamilyRole.traveller) m.userId: m.name,
    };
  } on Object {
    return const {};
  }
}

/// Whether the guardian may still see the trip.
enum TripAccess {
  loading,

  /// Shared with me and the trip is running.
  granted,

  /// The traveller stopped sharing.
  revoked,

  /// The family link was removed.
  unlinked,

  /// The trip has ended; sharing ended with it.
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

/// Live view of one shared trip for a guardian: a full load, then Realtime
/// changes, plus a full reload every [refetchEvery] and on app resume in case
/// Realtime missed something. Stops listening as soon as access ends.
class SharedTripViewNotifier extends Notifier<SharedTripView> {
  SharedTripViewNotifier(this.tripId);

  final String tripId;

  static const refetchEvery = Duration(seconds: 60);

  StreamSubscription<SharedTripEvent>? _events;
  Timer? _refetch;
  bool _loading = false;

  @override
  SharedTripView build() {
    ref.watch(authUserProvider.select((user) => user?.id));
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
      if (trip == null || !trip.isActive) {
        await _accessEnded();
        return;
      }
      final points = await _repo.fetchPoints(tripId);
      if (!ref.mounted) return;
      state = state.copyWith(
        access: TripAccess.granted,
        trip: trip,
        points: _merge(points, state.points),
        refreshedAt: DateTime.now(),
        clearFailure: true,
      );
      _startLive();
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

  void _startLive() {
    _refetch ??= Timer.periodic(refetchEvery, (_) => refresh());
    _events ??= _repo.watch(tripId).listen(_onEvent);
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
        if (!trip.isActive) {
          unawaited(_accessEnded());
        } else {
          state = state.copyWith(trip: trip);
        }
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

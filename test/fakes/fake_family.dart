import 'dart:async';

import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/family/domain/entities/family_invite.dart';
import 'package:yatra_bharosa/features/family/domain/entities/family_member.dart';
import 'package:yatra_bharosa/features/family/domain/entities/shared_trip.dart';
import 'package:yatra_bharosa/features/family/domain/repositories/family_repository.dart';
import 'package:yatra_bharosa/features/family/domain/repositories/shared_trip_repository.dart';
import 'package:yatra_bharosa/features/family/domain/repositories/trip_sharing_remote.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/recorded_trip.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';

/// In-memory [FamilyRepository]. The server rules themselves are tested in
/// supabase/tests/family_sharing_rls_test.sql.
class FakeFamilyRepository implements FamilyRepository {
  final members_ = <FamilyMember>[];
  final invites = <PendingInvite>[];

  /// Codes that [acceptInvite] accepts, mapped to the traveller to link.
  final validCodes = <String, FamilyMember>{};
  AppFailure? failWith;
  var _next = 0;

  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<CreatedInvite> createInvite({
    required String label,
    required String relation,
  }) async {
    _check();
    final id = 'invite-${_next++}';
    final expires = DateTime.utc(2026, 12, 24, 9, 30);
    invites.add(
      PendingInvite(
        id: id,
        label: label.trim(),
        relation: relation,
        createdAt: DateTime.utc(2026, 12, 22, 9, 30),
        expiresAt: expires,
      ),
    );
    return CreatedInvite(id: id, code: 'ABCDE-FGH2J', expiresAt: expires);
  }

  @override
  Future<List<PendingInvite>> pendingInvites() async {
    _check();
    return List.of(invites);
  }

  @override
  Future<void> revokeInvite(String inviteId) async {
    _check();
    invites.removeWhere((i) => i.id == inviteId);
  }

  @override
  Future<InviteAcceptResult> acceptInvite(String code) async {
    _check();
    final traveller = validCodes.remove(code.trim().toUpperCase());
    if (traveller == null) {
      return const InviteAcceptResult(InviteAcceptStatus.invalid);
    }
    members_.add(traveller);
    return InviteAcceptResult(
      InviteAcceptStatus.ok,
      travellerName: traveller.name,
    );
  }

  @override
  Future<List<FamilyMember>> members() async {
    _check();
    return List.of(members_);
  }

  @override
  Future<void> removeLink(String linkId) async {
    _check();
    members_.removeWhere((m) => m.linkId == linkId);
  }

  static FamilyMember guardian(
    String id,
    String name, {
    String? phone,
    String? emergency,
    String? photoPath,
  }) => FamilyMember(
    linkId: 'link-$id',
    role: FamilyRole.guardian,
    userId: id,
    name: name,
    relation: 'Mother',
    contactPhone: phone,
    emergencyPhone: emergency,
    photoPath: photoPath,
    since: DateTime.utc(2026, 12, 1),
  );

  static FamilyMember traveller(
    String id,
    String name, {
    String? relation,
    String? phone,
  }) => FamilyMember(
    linkId: 'link-$id',
    role: FamilyRole.traveller,
    userId: id,
    name: name,
    relation: relation,
    contactPhone: phone,
    since: DateTime.utc(2026, 12, 1),
  );
}

/// Records sharing calls; behaves like the server (same rules as the SQL
/// RPCs for ids, ordering and the trip's last position), with switches for
/// network trouble.
class FakeTripSharingRemote implements TripSharingRemote {
  FakeTripSharingRemote({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// trip id -> guardians with access.
  final shares = <String, Set<String>>{};
  final ended = <String>{};

  /// Ended trips that did not reach their destination.
  final incomplete = <String>{};
  final uploaded = <String, TrackPoint>{};
  final calls = <String>[];

  /// Ids in the order the server first stored them.
  final storedOrder = <String>[];

  /// How often each id was sent (re-sending is allowed; storing twice not).
  final sendCount = <String, int>{};

  /// Thrown by every call while set (e.g. a NetworkFailure for offline).
  AppFailure? failWith;

  /// When set, sharing waits for it (a slow connection).
  Completer<void>? shareGate;

  /// Ids the "server" refuses as invalid.
  final refuse = <String>{};

  /// Upload call numbers (1-based) that fail before reaching the server.
  final failUploadCalls = <int>{};

  /// Upload call numbers whose points are stored but whose response is lost
  /// (the phone sees a network error).
  final loseResponseOnUploadCalls = <int>{};

  int uploadCalls = 0;

  /// The trip row's latest position and receive time, as `trips.last_*`.
  TrackPoint? lastPoint;
  DateTime? lastSyncedAt;

  /// (lastPointAt, lastSyncedAt) after every successful ingest: what a
  /// guardian could have seen at that moment.
  final snapshots = <({DateTime lastPointAt, DateTime lastSyncedAt})>[];

  void _check(String call) {
    calls.add(call);
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> shareTrip(RecordedTrip trip, Set<String> guardianIds) async {
    await shareGate?.future;
    _check('share');
    if (ended.contains(trip.id)) {
      throw const ValidationFailure('YB_TRIP_ENDED', 'YB_TRIP_ENDED');
    }
    shares[trip.id] = {...guardianIds};
  }

  @override
  Future<Set<String>> sharedWith(String tripId) async {
    _check('sharedWith');
    return {...?shares[tripId]};
  }

  @override
  Future<void> stopSharing(String tripId) async {
    _check('stop');
    shares[tripId] = {};
  }

  @override
  Future<void> endTrip(
    String tripId,
    DateTime endedAt, {
    required bool arrived,
  }) async {
    _check('end');
    if (!arrived) incomplete.add(tripId);
    // As on the server: whoever had access keeps it.
    ended.add(tripId);
  }

  @override
  Future<Set<String>> uploadPoints(
    String tripId,
    List<TrackPoint> points,
  ) async {
    _check('upload');
    final call = ++uploadCalls;
    if (failUploadCalls.contains(call)) {
      throw const NetworkFailure('connection reset');
    }
    for (final p in points) {
      sendCount[p.id] = (sendCount[p.id] ?? 0) + 1;
      if (refuse.contains(p.id) || uploaded.containsKey(p.id)) continue;
      uploaded[p.id] = p;
      storedOrder.add(p.id);
      if (lastPoint == null || p.recordedAt.isAfter(lastPoint!.recordedAt)) {
        lastPoint = p;
      }
    }
    lastSyncedAt = _clock();
    if (lastPoint != null) {
      snapshots.add((
        lastPointAt: lastPoint!.recordedAt,
        lastSyncedAt: lastSyncedAt!,
      ));
    }
    if (loseResponseOnUploadCalls.contains(call)) {
      throw const NetworkFailure('response lost');
    }
    return {
      for (final p in points)
        if (uploaded.containsKey(p.id)) p.id,
    };
  }
}

/// Server state as one guardian sees it, with a controllable live channel.
class FakeSharedTripRepository implements SharedTripRepository {
  final trips = <String, SharedTrip>{};
  final grants = <String, TripShareGrant>{};
  final points = <String, List<SharedPoint>>{};
  final _live = <String, StreamController<SharedTripEvent>>{};
  AppFailure? failWith;
  int fetchCount = 0;

  void _check() {
    if (failWith != null) throw failWith!;
  }

  /// Visible = share not revoked (what RLS allows).
  bool _visible(String tripId) =>
      (grants[tripId]?.isActive ?? false) && trips.containsKey(tripId);

  final _list = StreamController<void>.broadcast();

  /// The trips the list last asked to watch.
  Set<String>? watchedTrips;
  int listCount = 0;

  /// When set, loading the list waits for it.
  Completer<void>? listGate;

  /// Sends the Realtime signal that the list may have changed.
  void pushList() => _list.add(null);

  @override
  Stream<void> watchSharedWithMe(Set<String> activeTripIds) {
    watchedTrips = activeTripIds;
    return _list.stream;
  }

  /// Sends a Realtime event to whoever watches [tripId].
  void push(String tripId, SharedTripEvent event) => _live[tripId]?.add(event);

  bool isWatching(String tripId) => _live[tripId]?.hasListener ?? false;

  @override
  Future<List<({TripShareGrant grant, SharedTrip trip})>> sharedWithMe() async {
    listCount++;
    await listGate?.future;
    _check();
    return [
      for (final id in trips.keys)
        if (_visible(id)) (grant: grants[id]!, trip: trips[id]!),
    ];
  }

  @override
  Future<SharedTrip?> fetchTrip(String tripId) async {
    _check();
    fetchCount++;
    return _visible(tripId) ? trips[tripId] : null;
  }

  @override
  Future<TripShareGrant?> fetchGrant(String tripId) async {
    _check();
    return grants[tripId];
  }

  @override
  Future<List<SharedPoint>> fetchPoints(
    String tripId, {
    int limit = 2000,
  }) async {
    _check();
    return _visible(tripId) ? List.of(points[tripId] ?? const []) : const [];
  }

  @override
  Stream<SharedTripEvent> watch(String tripId) {
    final controller = StreamController<SharedTripEvent>();
    _live[tripId] = controller;
    controller.onListen = () =>
        controller.add(const ConnectionChanged(LiveConnection.live));
    return controller.stream;
  }
}

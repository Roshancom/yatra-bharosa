import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';

/// [SharedTripRepository] over PostgREST reads and Supabase Realtime.
///
/// Realtime applies the same RLS policies as reads: once a share is revoked
/// or the trip ends, its trip and point changes stop arriving, while the
/// guardian's own share row (no location in it) still reports the revocation.
class SupabaseSharedTripRepository implements SharedTripRepository {
  SupabaseSharedTripRepository(this._client);

  final SupabaseClient _client;

  static const _tripColumns =
      'id, owner_id, origin_label, destination_label, status, started_at, '
      'ended_at, last_lat, last_lng, last_accuracy_m, last_speed_mps, '
      'last_point_at, last_synced_at, point_count';

  String? get _me => _client.auth.currentUser?.id;

  @override
  Future<List<({TripShareGrant grant, SharedTrip trip})>>
  sharedWithMe() => ErrorMapper.guard(() async {
    final me = _me;
    if (me == null) return const [];
    final rows = await _client
        .from('trip_shares')
        .select(
          'trip_id, shared_at, revoked_at, revoke_reason, trips($_tripColumns)',
        )
        .eq('guardian_id', me)
        .isFilter('revoked_at', null)
        .order('shared_at', ascending: false);
    return [
      for (final row in rows)
        // The embedded trip is null when RLS hides it (e.g. ended).
        if (row['trips'] case final Map<String, dynamic> trip)
          (grant: TripShareGrant.fromRow(row), trip: SharedTrip.fromRow(trip)),
    ];
  });

  @override
  Future<SharedTrip?> fetchTrip(String tripId) => ErrorMapper.guard(() async {
    final row = await _client
        .from('trips')
        .select(_tripColumns)
        .eq('id', tripId)
        .maybeSingle();
    return row == null ? null : SharedTrip.fromRow(row);
  });

  @override
  Future<TripShareGrant?> fetchGrant(String tripId) =>
      ErrorMapper.guard(() async {
        final me = _me;
        if (me == null) return null;
        final row = await _client
            .from('trip_shares')
            .select('trip_id, shared_at, revoked_at, revoke_reason')
            .eq('trip_id', tripId)
            .eq('guardian_id', me)
            .maybeSingle();
        return row == null ? null : TripShareGrant.fromRow(row);
      });

  @override
  Future<List<SharedPoint>> fetchPoints(String tripId, {int limit = 2000}) =>
      ErrorMapper.guard(() async {
        final rows = await _client
            .from('location_points')
            .select('id, recorded_at, lat, lng, accuracy_m, speed_mps')
            .eq('trip_id', tripId)
            .order('recorded_at', ascending: false)
            .limit(limit);
        return [for (final r in rows.reversed) SharedPoint.fromRow(r)];
      });

  @override
  Stream<SharedTripEvent> watch(String tripId) {
    late final StreamController<SharedTripEvent> controller;
    RealtimeChannel? channel;

    void emit(SharedTripEvent event) {
      if (!controller.isClosed) controller.add(event);
    }

    PostgresChangeFilter byTrip(String column) => PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: column,
      value: tripId,
    );

    controller = StreamController<SharedTripEvent>(
      onListen: () {
        emit(const ConnectionChanged(LiveConnection.connecting));
        final me = _me;
        channel = _client
            .channel('trip-view:$tripId')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'trips',
              filter: byTrip('id'),
              callback: (p) =>
                  emit(TripChanged(SharedTrip.fromRow(p.newRecord))),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'location_points',
              filter: byTrip('trip_id'),
              callback: (p) =>
                  emit(PointAdded(SharedPoint.fromRow(p.newRecord))),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'trip_shares',
              filter: byTrip('trip_id'),
              callback: (p) {
                final row = p.newRecord;
                // Only my own share matters (an owner would see all of them).
                if (row.isNotEmpty && row['guardian_id'] == me) {
                  emit(ShareChanged(TripShareGrant.fromRow(row)));
                }
              },
            )
            .subscribe((status, error) {
              emit(
                ConnectionChanged(switch (status) {
                  RealtimeSubscribeStatus.subscribed => LiveConnection.live,
                  RealtimeSubscribeStatus.channelError ||
                  RealtimeSubscribeStatus.timedOut ||
                  RealtimeSubscribeStatus.closed => LiveConnection.offline,
                }),
              );
            });
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return controller.stream;
  }
}

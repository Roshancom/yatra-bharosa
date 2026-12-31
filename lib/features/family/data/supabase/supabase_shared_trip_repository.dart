import 'dart:async';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/shared_trip.dart';
import '../../domain/repositories/shared_trip_repository.dart';

/// [SharedTripRepository] over PostgREST reads and Supabase Realtime.
///
/// Realtime applies the same RLS policies as reads: once a share is revoked,
/// its trip and point changes stop arriving, while the guardian's own share
/// row (no location in it) still reports the revocation.
class SupabaseSharedTripRepository implements SharedTripRepository {
  SupabaseSharedTripRepository(this._client);

  final SupabaseClient _client;
  int _channelCount = 0;

  /// All columns, so the app also works against a server that does not have
  /// the newest optional ones yet.
  static const _tripColumns = '*';

  String? get _me => _client.auth.currentUser?.id;

  @override
  Future<List<({TripShareGrant grant, SharedTrip trip})>>
  sharedWithMe() => ErrorMapper.guard(() async {
    final me = _me;
    if (me == null) {
      throw const SessionExpiredFailure('No session for shared trips');
    }
    final rows = await _client
        .from('trip_shares')
        .select(
          'trip_id, shared_at, revoked_at, revoke_reason, trips($_tripColumns)',
        )
        .eq('guardian_id', me)
        .isFilter('revoked_at', null)
        .order('shared_at', ascending: false);
    final shared = [
      for (final row in rows)
        // Null when RLS hides the trip although the share is not revoked.
        if (row['trips'] case final Map<String, dynamic> trip)
          (grant: TripShareGrant.fromRow(row), trip: SharedTrip.fromRow(trip)),
    ];
    if (shared.isEmpty && rows.isNotEmpty) {
      throw const PermissionDeniedFailure('Shared trips are not readable');
    }
    return shared;
  });

  @override
  Stream<void> watchSharedWithMe(Set<String> activeTripIds) {
    late final StreamController<void> controller;
    RealtimeChannel? channel;

    void changed() {
      if (!controller.isClosed) controller.add(null);
    }

    controller = StreamController<void>(
      onListen: () {
        final me = _me;
        if (me == null) return;
        var c = _client
            // A new name each time: the previous channel may still be closing.
            .channel('shared-with-me:${_channelCount++}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'trip_shares',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'guardian_id',
                value: me,
              ),
              callback: (_) => changed(),
            );
        if (activeTripIds.isNotEmpty) {
          c = c.onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'trips',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.inFilter,
              column: 'id',
              // Realtime accepts at most 100 values.
              value: activeTripIds.take(100).toList(),
            ),
            callback: (_) => changed(),
          );
        }
        channel = c.subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) changed();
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
        // The server returns at most 1000 rows per request.
        const pageSize = 1000;
        final rows = <Map<String, dynamic>>[];
        while (rows.length < limit) {
          final page = await _client
              .from('location_points')
              .select('id, recorded_at, lat, lng, accuracy_m, speed_mps')
              .eq('trip_id', tripId)
              .order('recorded_at', ascending: false)
              .order('id')
              .range(rows.length, min(rows.length + pageSize, limit) - 1);
          rows.addAll(page);
          if (page.length < pageSize) break;
        }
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

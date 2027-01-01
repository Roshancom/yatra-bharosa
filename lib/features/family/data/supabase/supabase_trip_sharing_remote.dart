import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../trips/domain/entities/recorded_trip.dart';
import '../../../trips/domain/entities/track_point.dart';
import '../../domain/repositories/trip_sharing_remote.dart';

/// [TripSharingRemote] over the sharing RPCs (security definer, each checks
/// that the caller owns the trip and that every guardian is active family).
///
/// Every call has a [timeout]: on a weak signal a request can hang for
/// minutes, which would hold up the sync. A call that timed out may still
/// have been applied by the server; repeating it is harmless (point ids are
/// ignored when already stored; share/stop/end are idempotent).
class SupabaseTripSharingRemote implements TripSharingRemote {
  SupabaseTripSharingRemote(
    this._client, {
    this.timeout = const Duration(seconds: 20),
  });

  final SupabaseClient _client;
  final Duration timeout;

  Future<T> _call<T>(Future<T> Function() request) => ErrorMapper.guard(() {
    // Without a session the server only answers "permission denied",
    // which would hide the real reason.
    if (_client.auth.currentSession == null) {
      throw const SessionExpiredFailure('No session for sharing');
    }
    return request().timeout(timeout);
  });

  @override
  Future<void> shareTrip(RecordedTrip trip, Set<String> guardianIds) =>
      _call(() async {
        final params = {
          'p_trip': trip.id,
          'p_origin': trip.originLabel,
          'p_destination': trip.destinationLabel,
          'p_started_at': trip.startedAt.toUtc().toIso8601String(),
          'p_guardian_ids': guardianIds.toList(),
        };
        final origin = trip.planned.origin;
        final destination = trip.planned.destination;
        final places = {
          if (origin != null) ...{
            'p_origin_lat': origin.latitude,
            'p_origin_lng': origin.longitude,
          },
          if (destination != null) ...{
            'p_destination_lat': destination.latitude,
            'p_destination_lng': destination.longitude,
          },
        };
        try {
          await _client.rpc<dynamic>(
            'share_trip',
            params: {...params, ...places},
          );
        } on PostgrestException catch (e) {
          // A server without migration 20261230000000 does not know the map
          // positions. Sharing matters more than the route line.
          if (e.code != 'PGRST202' || places.isEmpty) rethrow;
          await _client.rpc<dynamic>('share_trip', params: params);
        }
      });

  @override
  Future<Set<String>> sharedWith(String tripId) => _call(() async {
    final rows = await _client
        .from('trip_shares')
        .select('guardian_id')
        .eq('trip_id', tripId)
        .isFilter('revoked_at', null);
    return {for (final r in rows) r['guardian_id'] as String};
  });

  @override
  Future<void> stopSharing(String tripId) => _call(
    () => _client.rpc<void>('stop_trip_sharing', params: {'p_trip': tripId}),
  );

  @override
  Future<void> endTrip(
    String tripId,
    DateTime endedAt, {
    required bool arrived,
  }) => _call(() async {
    final params = {
      'p_trip': tripId,
      'p_ended_at': endedAt.toUtc().toIso8601String(),
    };
    try {
      await _client.rpc<void>(
        'end_shared_trip',
        params: {...params, if (!arrived) 'p_arrived': false},
      );
    } on PostgrestException catch (e) {
      // A server without migration 20261231000000 cannot store "incomplete".
      // The trip must still end there.
      if (e.code != 'PGRST202' || arrived) rethrow;
      await _client.rpc<void>('end_shared_trip', params: params);
    }
  });

  @override
  Future<Set<String>> uploadPoints(String tripId, List<TrackPoint> points) =>
      _call(() async {
        final ids = await _client.rpc<List<dynamic>>(
          'ingest_location_points',
          params: {
            'p_trip': tripId,
            'p_points': [
              for (final p in points)
                {
                  'id': p.id,
                  'recorded_at': p.recordedAt.toUtc().toIso8601String(),
                  'lat': p.latitude,
                  'lng': p.longitude,
                  'accuracy_m': p.accuracyM,
                  'speed_mps': p.speedMps,
                  'heading_deg': p.headingDeg,
                  'altitude_m': p.altitudeM,
                  'is_mock': p.isMock,
                },
            ],
          },
        );
        return {for (final id in ids) id as String};
      });
}

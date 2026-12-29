import '../entities/location_fix.dart';
import '../entities/recorded_trip.dart';
import '../entities/track_point.dart';
import '../repositories/recorded_trip_repository.dart';
import 'track_point_filter.dart';

/// Outcome of offering one fix to the recorder.
sealed class RecordResult {
  const RecordResult();
}

final class PointStored extends RecordResult {
  const PointStored(this.point, this.distanceDeltaM);
  final TrackPoint point;
  final double distanceDeltaM;
}

final class FixRejected extends RecordResult {
  const FixRejected(this.reason);
  final RejectReason reason;
}

/// The trip is no longer recording (paused or ended meanwhile).
final class NotRecording extends RecordResult {
  const NotRecording();
}

/// Turns raw fixes into stored trip points. Runs inside the tracking service;
/// contains no platform code so it is unit-tested with a fake repository.
class TripRecorder {
  TripRecorder({
    required this._repository,
    required this._newId,
    this._filter = const TrackPointFilter(),
  });

  final RecordedTripRepository _repository;
  final String Function() _newId;
  final TrackPointFilter _filter;

  String? _tripId;
  TrackPoint? _last;

  Future<RecordResult> record(RecordedTrip trip, LocationFix fix) async {
    if (trip.phase != TripPhase.recording) return const NotRecording();
    if (_tripId != trip.id) {
      _tripId = trip.id;
      _last = await _repository.lastPoint(trip.id);
    }
    final decision = _filter.evaluate(
      fix: fix,
      previous: _last,
      segment: trip.segment,
    );
    switch (decision) {
      case RejectFix(:final reason):
        return FixRejected(reason);
      case AcceptFix(:final distanceDeltaM):
        final point = TrackPoint(
          id: _newId(),
          tripId: trip.id,
          segment: trip.segment,
          recordedAt: fix.recordedAt.toUtc(),
          latitude: fix.latitude,
          longitude: fix.longitude,
          accuracyM: fix.accuracyM,
          altitudeM: fix.altitudeM,
          speedMps: fix.speedMps,
          headingDeg: fix.headingDeg,
          isMock: fix.isMock,
        );
        final stored = await _repository.appendPoint(
          point,
          distanceDeltaM: distanceDeltaM,
        );
        if (!stored) return const NotRecording();
        _last = point;
        return PointStored(point, distanceDeltaM);
    }
  }
}

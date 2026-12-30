import '../entities/location_fix.dart';
import '../entities/track_point.dart';
import 'geo_distance.dart';

/// Why a fix was not stored.
enum RejectReason {
  invalidCoordinates,
  inaccurate,
  outOfOrder,
  impossibleJump,
  stationary,
}

sealed class FilterDecision {
  const FilterDecision();
}

/// Store the fix and add [distanceDeltaM] to the trip distance.
final class AcceptFix extends FilterDecision {
  const AcceptFix(this.distanceDeltaM);
  final double distanceDeltaM;
}

final class RejectFix extends FilterDecision {
  const RejectFix(this.reason);
  final RejectReason reason;
}

/// Decides which raw GPS fixes become trip points, and how much distance each
/// one adds. Pure and deterministic, so it is fully unit-tested.
///
/// Rules, in order:
/// 1. Coordinates must be real numbers in range.
/// 2. Fixes less accurate than [maxAccuracyM] are dropped (noise in tunnels,
///    valleys, indoors). Accuracy 0 means "unknown" and is accepted.
/// 3. The first fix of a recording segment is kept with no distance: distance
///    is never counted across a pause or an interruption.
/// 4. Fixes not newer than the previous point are dropped, which keeps points
///    in chronological order and removes duplicates.
/// 5. A hop implying more than [maxSpeedMps] is a GPS jump and is dropped.
/// 6. Movement smaller than the jitter threshold (the larger of [minMoveM] and
///    half the fix accuracy) is dropped, so a parked phone does not gain
///    distance; one point per [heartbeat] is still kept to show it is alive.
class TrackPointFilter {
  const TrackPointFilter({
    this.maxAccuracyM = 50,
    this.maxSpeedMps = 70, // 252 km/h: above anything on Nepal's roads
    this.minMoveM = 5,
    this.heartbeat = const Duration(seconds: 60),
  });

  final double maxAccuracyM;
  final double maxSpeedMps;
  final double minMoveM;
  final Duration heartbeat;

  FilterDecision evaluate({
    required LocationFix fix,
    required TrackPoint? previous,
    required int segment,
  }) {
    if (!_validCoordinates(fix.latitude, fix.longitude)) {
      return const RejectFix(RejectReason.invalidCoordinates);
    }
    if (fix.accuracyM.isNaN || fix.accuracyM > maxAccuracyM) {
      return const RejectFix(RejectReason.inaccurate);
    }
    if (previous == null || previous.segment != segment) {
      return const AcceptFix(0);
    }
    if (!fix.recordedAt.isAfter(previous.recordedAt)) {
      return const RejectFix(RejectReason.outOfOrder);
    }
    final distance = distanceMeters(
      previous.latitude,
      previous.longitude,
      fix.latitude,
      fix.longitude,
    );
    final seconds =
        fix.recordedAt.difference(previous.recordedAt).inMilliseconds / 1000;
    if (distance / seconds > maxSpeedMps) {
      return const RejectFix(RejectReason.impossibleJump);
    }
    final jitter = fix.accuracyM / 2 > minMoveM ? fix.accuracyM / 2 : minMoveM;
    if (distance < jitter) {
      final sincePrevious = fix.recordedAt.difference(previous.recordedAt);
      return sincePrevious >= heartbeat
          ? const AcceptFix(0)
          : const RejectFix(RejectReason.stationary);
    }
    return AcceptFix(distance);
  }

  static bool _validCoordinates(double lat, double lng) =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180 &&
      !(lat == 0 && lng == 0); // "null island": an uninitialised provider
}

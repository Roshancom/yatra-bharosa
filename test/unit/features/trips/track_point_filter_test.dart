import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/location_fix.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/track_point.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/geo_distance.dart';
import 'package:yatra_bharosa/features/trips/domain/tracking/track_point_filter.dart';

// Test coordinates only (near Kathmandu); production never hardcodes any.
const _lat = 27.7;
const _lng = 85.3;
final _t0 = DateTime.utc(2026, 12, 22, 8);

/// 0.001° of latitude ≈ 111.2 m.
const _metresPerMilliDegree = 111.195;

LocationFix _fix(
  double dLatMilli, {
  int seconds = 0,
  double accuracy = 8,
  double lat = _lat,
  double lng = _lng,
}) => LocationFix(
  latitude: lat + dLatMilli / 1000,
  longitude: lng,
  accuracyM: accuracy,
  recordedAt: _t0.add(Duration(seconds: seconds)),
);

TrackPoint _point({int seconds = 0, int segment = 0}) => TrackPoint(
  id: 'p',
  tripId: 't',
  segment: segment,
  recordedAt: _t0.add(Duration(seconds: seconds)),
  latitude: _lat,
  longitude: _lng,
  accuracyM: 8,
);

void main() {
  group('distanceMeters', () {
    test('matches known great-circle distances', () {
      expect(
        distanceMeters(_lat, _lng, _lat + 0.001, _lng),
        closeTo(111.2, 0.1),
      );
      expect(
        distanceMeters(_lat, _lng, _lat, _lng + 0.001),
        closeTo(98.45, 0.1),
      );
      // Kathmandu to Pokhara, straight line.
      expect(
        distanceMeters(27.7172, 85.3240, 28.2096, 83.9856),
        closeTo(142394, 50),
      );
      expect(distanceMeters(_lat, _lng, _lat, _lng), 0);
    });
  });

  group('TrackPointFilter', () {
    const filter = TrackPointFilter();
    double? accepted(FilterDecision d) =>
        d is AcceptFix ? d.distanceDeltaM : null;
    RejectReason? rejected(FilterDecision d) =>
        d is RejectFix ? d.reason : null;

    test('keeps the first fix of a segment without adding distance', () {
      expect(
        accepted(filter.evaluate(fix: _fix(0), previous: null, segment: 0)),
        0,
      );
      // A new segment never counts distance across the gap.
      final afterGap = filter.evaluate(
        fix: _fix(50, seconds: 600),
        previous: _point(segment: 0),
        segment: 1,
      );
      expect(accepted(afterGap), 0);
    });

    test('drops invalid coordinates', () {
      for (final fix in [
        _fix(0, lat: 0, lng: 0),
        _fix(0, lat: double.nan),
        _fix(0, lat: 91),
      ]) {
        expect(
          rejected(filter.evaluate(fix: fix, previous: null, segment: 0)),
          RejectReason.invalidCoordinates,
        );
      }
    });

    test('drops fixes less accurate than 50 m', () {
      expect(
        rejected(
          filter.evaluate(
            fix: _fix(0, accuracy: 51),
            previous: null,
            segment: 0,
          ),
        ),
        RejectReason.inaccurate,
      );
      expect(
        accepted(
          filter.evaluate(
            fix: _fix(0, accuracy: 50),
            previous: null,
            segment: 0,
          ),
        ),
        0,
      );
    });

    test('drops fixes that are not newer than the previous point', () {
      for (final seconds in [-5, 0]) {
        expect(
          rejected(
            filter.evaluate(
              fix: _fix(1, seconds: seconds),
              previous: _point(),
              segment: 0,
            ),
          ),
          RejectReason.outOfOrder,
        );
      }
    });

    test('drops impossible jumps (over 70 m/s)', () {
      // 1.1 km in 10 s = 111 m/s.
      expect(
        rejected(
          filter.evaluate(
            fix: _fix(10, seconds: 10),
            previous: _point(),
            segment: 0,
          ),
        ),
        RejectReason.impossibleJump,
      );
      // 1.1 km in 20 s = 56 m/s (fast highway bus is fine).
      expect(
        accepted(
          filter.evaluate(
            fix: _fix(10, seconds: 20),
            previous: _point(),
            segment: 0,
          ),
        ),
        closeTo(10 * _metresPerMilliDegree, 1),
      );
    });

    test('ignores GPS jitter while stationary, with a 60 s heartbeat', () {
      // ~3.3 m after 5 s: noise.
      expect(
        rejected(
          filter.evaluate(
            fix: _fix(0.03, seconds: 5),
            previous: _point(),
            segment: 0,
          ),
        ),
        RejectReason.stationary,
      );
      // Same after 60 s: kept as a heartbeat, adds no distance.
      expect(
        accepted(
          filter.evaluate(
            fix: _fix(0.03, seconds: 60),
            previous: _point(),
            segment: 0,
          ),
        ),
        0,
      );
    });

    test('jitter threshold grows with poor accuracy', () {
      // 11 m move with ±30 m accuracy (threshold 15 m): noise.
      expect(
        rejected(
          filter.evaluate(
            fix: _fix(0.1, seconds: 5, accuracy: 30),
            previous: _point(),
            segment: 0,
          ),
        ),
        RejectReason.stationary,
      );
      // 22 m move with the same accuracy: real movement.
      expect(
        accepted(
          filter.evaluate(
            fix: _fix(0.2, seconds: 5, accuracy: 30),
            previous: _point(),
            segment: 0,
          ),
        ),
        closeTo(0.2 * _metresPerMilliDegree, 0.1),
      );
    });
  });
}

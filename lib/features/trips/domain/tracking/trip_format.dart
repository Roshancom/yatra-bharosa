import '../entities/recorded_trip.dart';

/// Trip wording shared by the tracking notification and the screens.
abstract final class TripFormat {
  static String notificationTitle(RecordedTrip trip) =>
      'Recording trip to ${trip.destinationLabel}';

  static String notificationText(RecordedTrip trip, DateTime now) =>
      '${formatDistance(trip.distanceMeters)} · '
      '${formatDuration(trip.movingDuration(now))}';

  /// `850 m`, `12.4 km`.
  static String formatDistance(double meters) => meters < 1000
      ? '${meters.round()} m'
      : '${(meters / 1000).toStringAsFixed(meters < 100000 ? 1 : 0)} km';

  /// `45 s`, `12 min`, `2 h 05 min`.
  static String formatDuration(Duration d) {
    if (d.inMinutes < 1) return '${d.inSeconds} s';
    if (d.inHours < 1) return '${d.inMinutes} min';
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    return '${d.inHours} h $minutes min';
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// `14:05` in the phone's time zone.
  static String formatClock(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  /// `22 Dec 2026` in the phone's time zone.
  static String formatDate(DateTime time) {
    final local = time.toLocal();
    return '${local.day} ${_months[local.month - 1]} ${local.year}';
  }

  /// `22 Dec 2026, 14:05`.
  static String formatDateTime(DateTime time) =>
      '${formatDate(time)}, ${formatClock(time)}';

  /// `just now`, `40 s ago`, `3 min ago`.
  static String formatAgo(DateTime then, DateTime now) {
    final d = now.difference(then);
    if (d.inSeconds < 5) return 'just now';
    if (d.inMinutes < 1) return '${d.inSeconds} s ago';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    return 'at ${formatClock(then)}';
  }

  /// Speed in km/h, rounded.
  static int kmh(double metersPerSecond) => (metersPerSecond * 3.6).round();
}

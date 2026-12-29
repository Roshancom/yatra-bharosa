/// One raw reading from the device's location provider, before filtering.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.recordedAt,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    this.isMock = false,
  });

  final double latitude;
  final double longitude;

  /// Horizontal accuracy radius in metres (68% confidence). 0 means unknown.
  final double accuracyM;

  /// When the device took the fix (UTC).
  final DateTime recordedAt;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;

  /// Reported by Android when the fix comes from a mock-location app.
  final bool isMock;
}

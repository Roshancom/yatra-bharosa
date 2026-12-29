/// A GPS fix that passed filtering and was stored for a trip.
class TrackPoint {
  const TrackPoint({
    required this.id,
    required this.tripId,
    required this.segment,
    required this.recordedAt,
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    this.isMock = false,
  });

  final String id;
  final String tripId;

  /// Points of one recording segment form one continuous line; a new segment
  /// starts after every pause or interruption.
  final int segment;
  final DateTime recordedAt;
  final double latitude;
  final double longitude;
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;
  final bool isMock;
}

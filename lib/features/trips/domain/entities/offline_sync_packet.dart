/// Locally buffered telemetry packet waiting for internet reconnect.
class OfflineSyncPacket {
  const OfflineSyncPacket({
    required this.id,
    required this.tripId,
    required this.travelledKm,
    required this.speedKmh,
    required this.batteryPercent,
    required this.checkpointName,
    required this.recordedAtLabel,
    this.synced = false,
  });

  final String id;
  final String tripId;
  final int travelledKm;
  final int speedKmh;
  final int batteryPercent;
  final String checkpointName;
  final String recordedAtLabel;
  final bool synced;

  OfflineSyncPacket copyWith({bool? synced}) {
    return OfflineSyncPacket(
      id: id,
      tripId: tripId,
      travelledKm: travelledKm,
      speedKmh: speedKmh,
      batteryPercent: batteryPercent,
      checkpointName: checkpointName,
      recordedAtLabel: recordedAtLabel,
      synced: synced ?? this.synced,
    );
  }
}

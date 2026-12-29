import '../../domain/entities/offline_sync_packet.dart';
import '../../domain/entities/trip_history_record.dart';
import '../../domain/repositories/local_trip_storage.dart';

/// DEMO ONLY: in-memory storage; everything is lost when the app process ends.
/// Replaced by the Drift-backed offline store in roadmap phase P5.
class InMemoryTripStorage implements LocalTripStorage {
  final Map<String, List<OfflineSyncPacket>> _queues = {};
  final List<TripHistoryRecord> _yatriHistory = [];

  @override
  List<OfflineSyncPacket> getQueuedPackets(String tripId) {
    return List.unmodifiable(_queues[tripId] ?? const []);
  }

  @override
  void enqueuePacket(OfflineSyncPacket packet) {
    final list = _queues.putIfAbsent(packet.tripId, () => []);
    list.insert(0, packet);
  }

  @override
  void markAllSynced(String tripId) {
    final list = _queues[tripId];
    if (list == null) return;
    _queues[tripId] = [
      for (final packet in list) packet.copyWith(synced: true),
    ];
  }

  @override
  void clearTripQueue(String tripId) {
    _queues.remove(tripId);
  }

  @override
  List<TripHistoryRecord> getSavedYatriHistory() {
    return List.unmodifiable(_yatriHistory);
  }

  @override
  void appendYatriHistory(TripHistoryRecord record) {
    _yatriHistory.insert(0, record);
  }
}

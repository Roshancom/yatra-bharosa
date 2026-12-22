import '../data/models.dart';

/// Abstraction for persisting active trip state, offline sync packets, and trip history.
/// Can be backed by SQLite / Hive / SharedPreferences in production.
abstract interface class LocalTripStorage {
  List<OfflineSyncPacket> getQueuedPackets(String tripId);
  void enqueuePacket(OfflineSyncPacket packet);
  void markAllSynced(String tripId);
  void clearTripQueue(String tripId);

  List<TripHistoryRecord> getSavedYatriHistory();
  void appendYatriHistory(TripHistoryRecord record);
}

/// In-memory local storage preserving offline queues and completed trip history.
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

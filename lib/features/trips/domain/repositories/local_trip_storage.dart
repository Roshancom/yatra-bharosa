import '../entities/offline_sync_packet.dart';
import '../entities/trip_history_record.dart';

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

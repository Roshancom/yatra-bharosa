import '../entities/active_trip.dart';
import '../entities/offline_sync_packet.dart';
import '../entities/trip_enums.dart';
import '../repositories/local_trip_storage.dart';
import 'trip_gateways.dart';

/// Result of dispatching a telemetry packet or event across connectivity tiers.
class SyncDispatchResult {
  const SyncDispatchResult({
    required this.syncedToCloud,
    required this.sentViaSms,
    required this.queue,
    required this.statusLabel,
  });

  final bool syncedToCloud;
  final bool sentViaSms;
  final List<OfflineSyncPacket> queue;
  final String statusLabel;
}

/// Connectivity-aware sync coordinator:
/// 1) Online -> direct cloud upload + flush buffered packets
/// 2) SMS fallback -> compact SMS gateway dispatch + local cloud buffer
/// 3) Offline -> local queue persistence until network returns
class ConnectivitySyncService {
  ConnectivitySyncService({
    required this.storage,
    required this._remoteGateway,
    required this._smsGateway,
  });

  final LocalTripStorage storage;
  final RemoteTripGateway _remoteGateway;
  final SmsFallbackGateway _smsGateway;

  String formatSmsPayload(OfflineSyncPacket packet) {
    return 'YB|${packet.tripId}|${packet.checkpointName}|${packet.travelledKm}km|${packet.speedKmh}kmh|BAT:${packet.batteryPercent}%';
  }

  Future<SyncDispatchResult> dispatchTelemetry({
    required ActiveTrip trip,
    required OfflineSyncPacket packet,
  }) async {
    switch (trip.connectivity) {
      case ConnectivityChannel.online:
        await _remoteGateway.pushTelemetry(packet);
        storage.markAllSynced(trip.id);
        return SyncDispatchResult(
          syncedToCloud: true,
          sentViaSms: false,
          queue: storage.getQueuedPackets(trip.id),
          statusLabel: 'Synced online',
        );

      case ConnectivityChannel.smsFallback:
        final phones = trip.guardians.map((g) => g.phoneNumber).toList();
        final smsSent = await _smsGateway.sendSms(
          phoneNumbers: phones,
          body: formatSmsPayload(packet),
        );
        storage.enqueuePacket(packet);
        return SyncDispatchResult(
          syncedToCloud: false,
          sentViaSms: smsSent,
          queue: storage.getQueuedPackets(trip.id),
          statusLabel: smsSent
              ? 'SMS sent to ${phones.length} guardian(s) · queued for cloud'
              : 'Queued locally',
        );

      case ConnectivityChannel.offlineBuffered:
        storage.enqueuePacket(packet);
        return SyncDispatchResult(
          syncedToCloud: false,
          sentViaSms: false,
          queue: storage.getQueuedPackets(trip.id),
          statusLabel: 'Buffered offline on device',
        );
    }
  }

  Future<List<OfflineSyncPacket>> flushPendingQueue(ActiveTrip trip) async {
    final pending = storage
        .getQueuedPackets(trip.id)
        .where((p) => !p.synced)
        .toList();
    for (final packet in pending) {
      await _remoteGateway.pushTelemetry(packet);
    }
    storage.markAllSynced(trip.id);
    return storage.getQueuedPackets(trip.id);
  }
}

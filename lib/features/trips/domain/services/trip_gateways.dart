import '../entities/offline_sync_packet.dart';
import '../entities/trip_notification_event.dart';

/// Gateway abstraction for uploading telemetry when mobile internet is available.
abstract interface class RemoteTripGateway {
  Future<bool> pushTelemetry(OfflineSyncPacket packet);
  Future<bool> pushEvent(String tripId, TripNotificationEvent event);
}

/// Gateway abstraction for sending compact SMS updates when data is unavailable.
abstract interface class SmsFallbackGateway {
  Future<bool> sendSms({
    required List<String> phoneNumbers,
    required String body,
  });
}

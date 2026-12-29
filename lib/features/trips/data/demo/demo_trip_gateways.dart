import '../../domain/entities/offline_sync_packet.dart';
import '../../domain/entities/trip_notification_event.dart';
import '../../domain/services/trip_gateways.dart';

/// DEMO ONLY: pretends every upload succeeds. Replaced by the Supabase
/// sync engine in roadmap phase P7.
class DemoRemoteTripGateway implements RemoteTripGateway {
  @override
  Future<bool> pushTelemetry(OfflineSyncPacket packet) async => true;

  @override
  Future<bool> pushEvent(String tripId, TripNotificationEvent event) async =>
      true;
}

/// DEMO ONLY: records messages in memory instead of sending SMS. Replaced by
/// the SMS composer / Edge Function design in roadmap phase P10.
class DemoSmsFallbackGateway implements SmsFallbackGateway {
  final List<String> sentMessages = [];

  @override
  Future<bool> sendSms({
    required List<String> phoneNumbers,
    required String body,
  }) async {
    if (phoneNumbers.isEmpty) return false;
    sentMessages.add('To ${phoneNumbers.join(", ")}: $body');
    return true;
  }
}

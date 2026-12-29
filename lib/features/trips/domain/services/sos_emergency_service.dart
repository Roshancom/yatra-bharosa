import '../../../auth/domain/entities/user_profile.dart';
import '../entities/active_trip.dart';
import '../entities/trip_enums.dart';
import '../entities/trip_notification_event.dart';
import 'trip_gateways.dart';
import 'trip_progress_evaluator.dart';

/// Emergency SOS dispatcher (Slide 6D):
/// Captures latest GPS/checkpoint, notifies guardians & emergency contact,
/// and falls back to SMS if internet is unavailable.
class SosEmergencyService {
  SosEmergencyService({required this.smsGateway, required this.remoteGateway});

  final SmsFallbackGateway smsGateway;
  final RemoteTripGateway remoteGateway;

  Future<TripNotificationEvent> triggerSos({
    required ActiveTrip trip,
    required UserProfile? profile,
    String note = 'Traveler requested immediate emergency assistance.',
  }) async {
    final now = DateTime.now();
    final timeLabel = TripProgressEvaluator.formatTimeLabel(now);
    final checkpointName = trip.currentCheckpoint?.name ?? trip.origin;

    final recipients = <String>[
      ...trip.guardians.map((g) => g.phoneNumber),
      if (profile?.emergencyContact != null &&
          profile!.emergencyContact!.trim().isNotEmpty)
        profile.emergencyContact!.trim(),
    ];

    final event = TripNotificationEvent(
      id: 'sos-${now.millisecondsSinceEpoch}',
      type: TripEventType.sosTriggered,
      title: 'SOS Emergency Alert',
      message:
          'SOS near $checkpointName (${trip.travelledKm} km). $note Notified ${recipients.length} contact(s).',
      timestampLabel: timeLabel,
      channel: trip.connectivity,
      synced: trip.connectivity == ConnectivityChannel.online,
    );

    if (trip.connectivity == ConnectivityChannel.online) {
      await remoteGateway.pushEvent(trip.id, event);
    }
    // Always attempt SMS dispatch for emergency reliability when contacts exist.
    await smsGateway.sendSms(
      phoneNumbers: recipients,
      body:
          'SOS YATRA BHAROSA|${profile?.fullName ?? "Yatri"}|Near $checkpointName|${trip.travelledKm}km|Link:${trip.trackingLink}',
    );

    return event;
  }
}

import 'trip_enums.dart';

/// Smart notification / incident event generated during a trip.
class TripNotificationEvent {
  const TripNotificationEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.timestampLabel,
    required this.channel,
    this.synced = true,
  });

  final String id;
  final TripEventType type;
  final String title;
  final String message;
  final String timestampLabel;
  final ConnectivityChannel channel;
  final bool synced;

  TripNotificationEvent copyWith({bool? synced}) {
    return TripNotificationEvent(
      id: id,
      type: type,
      title: title,
      message: message,
      timestampLabel: timestampLabel,
      channel: channel,
      synced: synced ?? this.synced,
    );
  }
}

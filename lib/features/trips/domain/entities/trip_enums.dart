/// Connectivity channel used for journey telemetry.
enum ConnectivityChannel { online, smsFallback, offlineBuffered }

/// Status of a highway checkpoint along a route.
enum CheckpointStatus { passed, current, upcoming, delayed }

/// Automated event notifications sent to guardians.
enum TripEventType {
  tripStarted,
  checkpointCrossed,
  lowBattery,
  delayedCheckpoint,
  networkUnavailable,
  smsDispatched,
  sosTriggered,
  tripCompleted,
}

/// Status of a Yatri trip as seen by a guardian.
enum TripStatus { live, scheduled, none, completed }

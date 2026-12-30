import '../entities/recorded_trip.dart';

/// What the background tracker reports to the UI.
enum TrackingSignal { pointRecorded, tripPaused, locationOff, locationOn }

/// Controls the background (foreground-service) tracker that records GPS
/// points while the app is in the background or closed.
abstract interface class TrackingServiceController {
  /// Whether recording continues with the app closed. False in a browser,
  /// where only the open page can record.
  bool get recordsInBackground;

  Future<bool> isRunning();

  /// Starts recording [trip]; throws an `AppFailure` if Android refuses.
  Future<void> start(RecordedTrip trip);

  Future<void> stop();

  /// Events from the tracker (only while this app process is alive).
  Stream<TrackingSignal> get signals;

  /// False when Android battery optimisation may stop the tracker while the
  /// screen is off (common on some phone brands).
  Future<bool> canRunUnrestricted();

  /// Opens the system screen where the user can exempt the app.
  Future<void> openBatterySettings();
}

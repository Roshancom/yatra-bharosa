import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/location_fix.dart';
import '../../domain/services/location_service.dart';

/// [LocationService] on the device's GPS through `geolocator`.
///
/// Works in both isolates: the UI (permission prompts) and the tracking
/// service (fix stream; it never prompts).
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  /// Fixes come from Android's LocationManager (GPS), not Google's fused
  /// provider. The fused provider runs a location-settings check that opens
  /// Google's "improve location accuracy" dialog when that option is off,
  /// and fails with a false "location disabled" in the tracking service,
  /// which has no Activity. Seen on the emulator. Showing the dialog from the
  /// app also looped: dismissing it resumes the app, which asks again. GPS
  /// is what a road tracker needs anyway.
  static const _forceLocationManager = true;

  /// High accuracy, at most one fix every 5 s, and only after moving 5 m;
  /// the TrackPointFilter does the finer filtering.
  static LocationSettings get _trackingSettings => AndroidSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 5,
    intervalDuration: const Duration(seconds: 5),
    forceLocationManager: _forceLocationManager,
  );

  /// A last-known fix younger than this is good enough for "you are here".
  static const _lastKnownMaxAge = Duration(minutes: 2);

  @override
  bool get canOpenSettings => true;

  @override
  Future<LocationAccessProblem?> checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccessProblem.serviceDisabled;
    }
    return _problemFor(await Geolocator.checkPermission());
  }

  @override
  Future<LocationAccessProblem?> requestAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccessProblem.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    final needsPrompt =
        permission == LocationPermission.denied ||
        (_isGranted(permission) &&
            await Geolocator.getLocationAccuracy() ==
                LocationAccuracyStatus.reduced);
    if (needsPrompt) {
      // On Android 12+ asking again while only approximate is granted shows
      // the "change to precise location" dialog.
      permission = await Geolocator.requestPermission();
    }
    return _problemFor(permission);
  }

  Future<LocationAccessProblem?> _problemFor(
    LocationPermission permission,
  ) async {
    switch (permission) {
      case LocationPermission.deniedForever:
        return LocationAccessProblem.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationAccessProblem.denied;
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        final accuracy = await Geolocator.getLocationAccuracy();
        return accuracy == LocationAccuracyStatus.reduced
            ? LocationAccessProblem.approximateOnly
            : null;
    }
  }

  static bool _isGranted(LocationPermission p) =>
      p == LocationPermission.whileInUse || p == LocationPermission.always;

  @override
  Future<void> openSettingsFor(LocationAccessProblem problem) async {
    if (problem == LocationAccessProblem.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  @override
  Stream<bool> serviceEnabledChanges() => Geolocator.getServiceStatusStream()
      .map((status) => status == ServiceStatus.enabled);

  @override
  Stream<LocationFix> fixes() =>
      Geolocator.getPositionStream(locationSettings: _trackingSettings)
          .map(_toFix)
          .transform(mapErrors());

  @override
  Future<LocationFix> currentFix() async {
    try {
      final last = await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: _forceLocationManager,
      );
      if (last != null &&
          DateTime.now().difference(last.timestamp) < _lastKnownMaxAge &&
          last.accuracy <= 100) {
        return _toFix(last);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          forceLocationManager: _forceLocationManager,
          timeLimit: const Duration(seconds: 30),
        ),
      );
      return _toFix(position);
    } catch (error, stack) {
      Error.throwWithStackTrace(mapError(error), stack);
    }
  }

  static LocationFix _toFix(Position p) => LocationFix(
    latitude: p.latitude,
    longitude: p.longitude,
    accuracyM: p.accuracy,
    recordedAt: p.timestamp.toUtc(),
    altitudeM: p.altitude == 0 ? null : p.altitude,
    speedMps: p.speed < 0 ? null : p.speed,
    headingDeg: p.heading < 0 ? null : p.heading,
    isMock: p.isMocked,
  );

  /// Turns plugin errors into `AppFailure`s; shared with the web service.
  static StreamTransformer<LocationFix, LocationFix> mapErrors() =>
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) =>
            sink.addError(mapError(error), stack),
      );

  static Object mapError(Object error) => switch (error) {
    LocationServiceDisabledException() => const LocationAccessFailure(
      LocationAccessProblem.serviceDisabled,
    ),
    PermissionDeniedException() => const LocationAccessFailure(
      LocationAccessProblem.denied,
    ),
    TimeoutException() => const UnexpectedFailure(
      'No GPS fix within the time limit',
    ),
    AppFailure() => error,
    _ => UnexpectedFailure('Location error: ${error.runtimeType}', error),
  };
}

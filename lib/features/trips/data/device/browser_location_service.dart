import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/location_fix.dart';
import '../../domain/services/location_service.dart';
import 'geolocator_location_service.dart';

/// [LocationService] for the web build, on the browser's Geolocation API.
///
/// The `geolocator` web plugin throws for the calls the Android service
/// needs (location accuracy, last known position, settings screens, service
/// status), so this class uses only what browsers offer.
class BrowserLocationService implements LocationService {
  const BrowserLocationService();

  static const _settings = LocationSettings(accuracy: LocationAccuracy.high);
  static const _fixTimeout = Duration(seconds: 30);

  @override
  bool get canOpenSettings => false;

  @override
  Future<LocationAccessProblem?> checkAccess() async =>
      _problemFor(await Geolocator.checkPermission());

  @override
  Future<LocationAccessProblem?> requestAccess() async {
    final before = await Geolocator.checkPermission();
    if (_problemFor(before) == null) return null;
    final answer = await Geolocator.requestPermission();
    if (_problemFor(answer) == null) return null;
    // The plugin calls every failure "denied forever", also when permission
    // was given but no position was found, or the prompt was only closed.
    // The browser's own permission state tells these apart.
    final after = await Geolocator.checkPermission();
    return _problemFor(
      after == LocationPermission.unableToDetermine ? answer : after,
    );
  }

  static LocationAccessProblem? _problemFor(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.whileInUse || LocationPermission.always => null,
        LocationPermission.deniedForever => LocationAccessProblem.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccessProblem.denied,
      };

  /// Browsers do not let a page open their settings; see [canOpenSettings].
  @override
  Future<void> openSettingsFor(LocationAccessProblem problem) async {}

  /// Browsers do not report the device's location switch.
  @override
  Stream<bool> serviceEnabledChanges() => const Stream.empty();

  @override
  Stream<LocationFix> fixes() =>
      Geolocator.getPositionStream(locationSettings: _settings)
          .map(_toFix)
          .transform(GeolocatorLocationService.mapErrors());

  @override
  Future<LocationFix> currentFix() async {
    try {
      // The time limit is applied here: the web plugin passes its own to the
      // browser in the wrong unit.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: _settings,
      ).timeout(_fixTimeout);
      return _toFix(position);
    } catch (error, stack) {
      Error.throwWithStackTrace(
        GeolocatorLocationService.mapError(error),
        stack,
      );
    }
  }

  /// The plugin reports 0 when the browser gave no altitude, speed or
  /// heading (usual on computers), so 0 is stored as "unknown".
  static LocationFix _toFix(Position p) => LocationFix(
    latitude: p.latitude,
    longitude: p.longitude,
    accuracyM: p.accuracy,
    recordedAt: p.timestamp.toUtc(),
    altitudeM: _known(p.altitude),
    speedMps: _known(p.speed),
    headingDeg: _known(p.heading),
    isMock: p.isMocked,
  );

  static double? _known(double value) =>
      value == 0 || value.isNaN ? null : value;
}

import 'dart:async';

import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/location_fix.dart';
import 'package:yatra_bharosa/features/trips/domain/services/location_service.dart';

/// Scriptable [LocationService]: set [problem] for what checkAccess reports
/// and [problemAfterRequest] for the result of the permission prompt.
class FakeLocationService implements LocationService {
  FakeLocationService({this.problem, this.fix});

  LocationAccessProblem? problem;

  /// What the user "answers" in the permission prompt; defaults to [problem].
  LocationAccessProblem? Function()? onRequest;
  LocationFix? fix;
  int requestCount = 0;
  final openedSettings = <LocationAccessProblem>[];
  final _fixes = StreamController<LocationFix>.broadcast();
  final _service = StreamController<bool>.broadcast();

  void emitFix(LocationFix value) => _fixes.add(value);

  @override
  bool canOpenSettings = true;

  @override
  Future<LocationAccessProblem?> checkAccess() async => problem;

  @override
  Future<LocationAccessProblem?> requestAccess() async {
    requestCount++;
    if (onRequest != null) problem = onRequest!();
    return problem;
  }

  @override
  Future<void> openSettingsFor(LocationAccessProblem p) async =>
      openedSettings.add(p);

  @override
  Stream<bool> serviceEnabledChanges() => _service.stream;

  @override
  Stream<LocationFix> fixes() => _fixes.stream;

  @override
  Future<LocationFix> currentFix() async {
    if (problem != null) throw LocationAccessFailure(problem!);
    final value = fix;
    if (value == null) throw const UnexpectedFailure('No GPS fix');
    return value;
  }
}

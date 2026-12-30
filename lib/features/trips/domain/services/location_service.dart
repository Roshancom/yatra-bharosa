import '../../../../core/error/app_failure.dart';
import '../entities/location_fix.dart';

/// Access to the device's location: permission state and the GPS stream.
abstract interface class LocationService {
  /// Null when location can be used, otherwise what is in the way.
  Future<LocationAccessProblem?> checkAccess();

  /// Asks the user for permission when that is still possible, and returns
  /// the remaining problem (null when granted).
  Future<LocationAccessProblem?> requestAccess();

  /// Whether [openSettingsFor] can open a settings screen (not in browsers).
  bool get canOpenSettings;

  /// Opens the system screen that fixes [problem].
  Future<void> openSettingsFor(LocationAccessProblem problem);

  /// Emits whenever the phone's location setting is switched on or off.
  Stream<bool> serviceEnabledChanges();

  /// High-accuracy fixes. Errors are `LocationAccessFailure`s.
  Stream<LocationFix> fixes();

  /// One current fix, for showing "you are here" before a trip starts.
  Future<LocationFix> currentFix();
}

import '../../../../core/domain/app_mode.dart';

/// Device-local user preferences.
abstract interface class SettingsRepository {
  /// The mode the user last chose, or null on first launch.
  Future<AppMode?> readLastAppMode();

  Future<void> saveAppMode(AppMode mode);
}

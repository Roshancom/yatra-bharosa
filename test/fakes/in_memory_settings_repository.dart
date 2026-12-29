import 'package:yatra_bharosa/core/domain/app_mode.dart';
import 'package:yatra_bharosa/features/settings/domain/repositories/settings_repository.dart';

/// Test double for [SettingsRepository] that keeps values in memory.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this.savedMode]);

  AppMode? savedMode;

  @override
  Future<AppMode?> readLastAppMode() async => savedMode;

  @override
  Future<void> saveAppMode(AppMode mode) async => savedMode = mode;
}

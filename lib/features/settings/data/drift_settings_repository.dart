import '../../../core/database/key_value_store.dart';
import '../../../core/domain/app_mode.dart';
import '../domain/repositories/settings_repository.dart';

/// [SettingsRepository] stored in the Drift key/value table.
class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._store);

  static const appModeKey = 'settings.app_mode';

  final KeyValueStore _store;

  @override
  Future<AppMode?> readLastAppMode() async {
    final raw = await _store.read(appModeKey);
    if (raw == null) return null;
    for (final mode in AppMode.values) {
      if (mode.name == raw) return mode;
    }
    return null; // Unknown value from an older/newer build: fall back.
  }

  @override
  Future<void> saveAppMode(AppMode mode) => _store.write(appModeKey, mode.name);
}

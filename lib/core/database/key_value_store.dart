import '../error/error_mapper.dart';
import 'app_database.dart';

/// Typed access to [KeyValueEntries]. Errors surface as `AppFailure`s.
class KeyValueStore {
  KeyValueStore(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<String?> read(String key) => ErrorMapper.guard(() async {
    final row = await (_db.select(
      _db.keyValueEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  });

  Future<void> write(String key, String value) => ErrorMapper.guard(() async {
    await _db
        .into(_db.keyValueEntries)
        .insertOnConflictUpdate(
          KeyValueEntriesCompanion.insert(
            key: key,
            value: value,
            updatedAtMs: _clock().toUtc().millisecondsSinceEpoch,
          ),
        );
  });

  Future<void> delete(String key) => ErrorMapper.guard(() async {
    await (_db.delete(
      _db.keyValueEntries,
    )..where((t) => t.key.equals(key))).go();
  });
}

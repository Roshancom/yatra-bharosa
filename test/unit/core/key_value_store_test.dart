import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/database/key_value_store.dart';
import 'package:yatra_bharosa/core/domain/app_mode.dart';
import 'package:yatra_bharosa/features/settings/data/drift_settings_repository.dart';

void main() {
  late AppDatabase db;
  late KeyValueStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = KeyValueStore(db, clock: () => DateTime.utc(2026, 12, 22));
  });
  tearDown(() => db.close());

  test('opens the current schema and enforces foreign keys', () async {
    expect(db.schemaVersion, 3);
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.data.values.first, 1);
  });

  test('KeyValueStore writes, overwrites, reads and deletes', () async {
    expect(await store.read('k'), isNull);
    await store.write('k', 'a');
    await store.write('k', 'b');
    expect(await store.read('k'), 'b');
    final row = await db.select(db.keyValueEntries).getSingle();
    expect(row.updatedAtMs, DateTime.utc(2026, 12, 22).millisecondsSinceEpoch);
    await store.delete('k');
    expect(await store.read('k'), isNull);
  });

  test('DriftSettingsRepository persists the app mode', () async {
    final repo = DriftSettingsRepository(store);
    expect(await repo.readLastAppMode(), isNull);
    await repo.saveAppMode(AppMode.abhibhavak);
    expect(await repo.readLastAppMode(), AppMode.abhibhavak);
  });

  test('unknown stored mode falls back to null', () async {
    await store.write(DriftSettingsRepository.appModeKey, 'pilot');
    expect(await DriftSettingsRepository(store).readLastAppMode(), isNull);
  });
}

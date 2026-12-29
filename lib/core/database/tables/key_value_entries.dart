import 'package:drift/drift.dart';

/// Small key/value settings (e.g. last app mode). Not for domain data:
/// trips, points and outbox items get their own typed tables.
@DataClassName('KeyValueEntry')
class KeyValueEntries extends Table {
  TextColumn get key => text().withLength(min: 1, max: 100)();

  TextColumn get value => text()();

  /// UTC epoch milliseconds of the last write.
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

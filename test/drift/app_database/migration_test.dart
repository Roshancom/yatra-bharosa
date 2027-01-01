// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // The following template shows how to write tests ensuring your migrations
  // preserve existing data.
  // Testing this can be useful for migrations that change existing columns
  // (e.g. by alterating their type or constraints). Migrations that only add
  // tables or columns typically don't need these advanced tests. For more
  // information, see https://drift.simonbinder.eu/migrations/tests/#verifying-data-integrity
  // TODO: This generated template shows how these tests could be written. Adopt
  // it to your own needs when testing migrations with data integrity.
  test('migration from v1 to v2 does not corrupt data', () async {
    // Add data to insert into the old database, and the expected rows after the
    // migration.
    // TODO: Fill these lists
    final oldKeyValueEntriesData = <v1.KeyValueEntriesData>[];
    final expectedNewKeyValueEntriesData = <v2.KeyValueEntriesData>[];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.keyValueEntries, oldKeyValueEntriesData);
      },
      validateItems: (newDb) async {
        expect(
          expectedNewKeyValueEntriesData,
          await newDb.select(newDb.keyValueEntries).get(),
        );
      },
    );
  });

  test('a trip recorded with v3 is kept by v4, without a plan', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) => batch.customStatement(
        'INSERT INTO local_trips (id, owner_id, origin_label, '
        'destination_label, phase, started_at_ms, share_state) '
        "VALUES ('t1', 'u1', 'Kathmandu', 'Pokhara', 'paused', 1000, 'active')",
      ),
      validateItems: (newDb) async {
        final row = await newDb
            .customSelect('SELECT * FROM local_trips')
            .getSingle();
        expect(row.data['id'], 't1');
        expect(row.data['share_state'], 'active');
        expect(row.data['planned_distance_m'], isNull);
        expect(row.data['share_with'], isNull);
      },
    );
  });

  test('a trip completed with v4 is kept by v5, arrival unknown', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) => batch.customStatement(
        'INSERT INTO local_trips (id, owner_id, origin_label, '
        'destination_label, phase, started_at_ms, ended_at_ms) '
        "VALUES ('t1', 'u1', 'Kathmandu', 'Pokhara', 'completed', 1000, 2000)",
      ),
      validateItems: (newDb) async {
        final row = await newDb
            .customSelect('SELECT * FROM local_trips')
            .getSingle();
        expect(row.data['phase'], 'completed');
        expect(row.data['ended_at_ms'], 2000);
        expect(row.data['arrived'], isNull);
      },
    );
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error/app_failure.dart';
import 'app_database.dart';
import 'key_value_store.dart';

/// The single [AppDatabase] instance, opened in `bootstrap()` and injected via
/// `ProviderScope.overrides` (tests inject an in-memory database).
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw const ConfigurationFailure(
    'appDatabaseProvider must be overridden in bootstrap or tests',
  ),
);

final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => KeyValueStore(ref.watch(appDatabaseProvider)),
);

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_env.dart';
import '../error/app_failure.dart';

/// Binds a repository/service provider while its production implementation
/// does not exist yet.
///
/// Returns [demo] only when `USE_DEMO_DATA=true` (never allowed in prod, see
/// `AppEnv.parse`). Otherwise throws [FeatureUnavailableFailure], which screens
/// render as "not available yet" instead of showing fabricated data.
/// Each call names the roadmap phase that replaces the demo source; delete the
/// call when that phase lands.
T bindDemoUntilImplemented<T>(
  Ref ref, {
  required String feature,
  required String phase,
  required T Function() demo,
}) {
  if (ref.watch(appEnvProvider).useDemoData) {
    return demo();
  }
  throw FeatureUnavailableFailure(
    '$feature has no production implementation yet (roadmap $phase)',
  );
}

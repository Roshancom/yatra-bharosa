import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/domain/app_mode.dart';
import '../core/theme/app_theme.dart';
import '../features/family/presentation/controllers/sharing_controllers.dart';
import '../features/profile_photo/profile_photo_di.dart';
import '../features/settings/presentation/app_mode_controller.dart';
import '../features/trips/presentation/controllers/trip_tracking_controllers.dart';
import 'router/app_router.dart';

/// Root widget. Expects a `ProviderScope` above it (see `bootstrap()`).
class YatraBharosaApp extends ConsumerWidget {
  const YatraBharosaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final router = ref.watch(goRouterProvider);
    // Trip recording runs for the app's whole life, on every screen: keep the
    // tracker reconciled and its updates flowing (no rebuilds from these).
    ref.listen(trackingLifecycleProvider, (_, _) {});
    ref.listen(trackerStatusProvider, (_, _) {});
    ref.listen(syncSchedulerProvider, (_, _) {});
    ref.listen(profilePhotoSchedulerProvider, (_, _) {});

    return MaterialApp.router(
      title: 'Yatra Bharosa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(isAbhibhavak: mode == AppMode.abhibhavak),
      routerConfig: router,
    );
  }
}

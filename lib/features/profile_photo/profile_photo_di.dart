import 'dart:async';

import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_env.dart';
import '../../core/database/database_providers.dart';
import '../../core/error/app_failure.dart';
import '../../core/error/error_reporter.dart';
import '../../core/network/connectivity_monitor.dart';
import '../../core/network/supabase_providers.dart';
import '../auth/auth_di.dart';
import '../auth/presentation/controllers/session_controller.dart';
import '../family/domain/sharing/sync_scheduler.dart';
import 'data/device_photo_files.dart';
import 'data/memory_photo_files.dart';
import 'data/supabase_photo_storage.dart';
import 'domain/profile_photo_contracts.dart';
import 'domain/profile_photo_sync.dart';

final photoFilesProvider = Provider<PhotoFiles>(
  (ref) => kIsWeb
      ? MemoryPhotoFiles()
      : DevicePhotoFiles(getApplicationSupportDirectory),
);

final photoStorageProvider = Provider<PhotoStorage>(
  (ref) => SupabasePhotoStorage(ref.watch(supabaseClientProvider)),
);

/// Null while signed out.
final profilePhotoSyncProvider = Provider<ProfilePhotoSync?>((ref) {
  final userId = ref.watch(authUserProvider.select((user) => user?.id));
  if (userId == null) return null;
  final sync = ProfilePhotoSync(
    userId: userId,
    store: ref.watch(keyValueStoreProvider),
    files: ref.watch(photoFilesProvider),
    storage: ref.watch(photoStorageProvider),
    profiles: ref.watch(profileRepositoryProvider),
    onSaved: (profile) =>
        ref.read(sessionProvider.notifier).profileChanged(profile),
  );
  ref.onDispose(sync.dispose);
  return sync;
});

/// Uploads waiting photo changes: at start-up, when the app returns or a
/// network appears, and with backoff after failures. Separate from the trip
/// scheduler, so a slow photo never holds up GPS points. Kept alive by the
/// app widget.
final profilePhotoSchedulerProvider = Provider<SyncScheduler?>((ref) {
  // Another account must not find this one's family photos on the phone.
  // Photos still waiting for upload are kept for their owner.
  ref.listen(sessionProvider, (before, now) {
    if (now.value is SignedOut && before?.value is! SignedOut) {
      unawaited(
        ref
            .read(photoFilesProvider)
            .clearCache()
            .catchError(
              (Object error, StackTrace stack) => ref
                  .read(errorReporterProvider)
                  .report(error, stack, context: 'clear photo cache'),
            ),
      );
    }
  });
  if (!ref.watch(appEnvProvider).isSupabaseConfigured) return null;
  final sync = ref.watch(profilePhotoSyncProvider);
  if (sync == null) return null;

  final scheduler = SyncScheduler(
    sync: sync.syncNow,
    connectivity: ref.watch(connectivityMonitorProvider),
  );
  final lifecycle = AppLifecycleListener(
    onResume: () => scheduler.requestSync(immediate: true),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    scheduler.dispose();
  });
  scheduler.start().catchError((Object error, StackTrace stack) {
    ref
        .read(errorReporterProvider)
        .report(error, stack, context: 'photo sync start');
  });
  return scheduler;
});

/// The user's photo change that is not on the server yet, if any.
final pendingPhotoProvider = StreamProvider<PendingPhoto?>(
  (ref) =>
      ref.watch(profilePhotoSyncProvider)?.watchPending() ?? Stream.value(null),
);

/// The user's own photo, including one that is still waiting for upload.
final myPhotoPathProvider = Provider<String?>((ref) {
  final pending = ref.watch(pendingPhotoProvider).value;
  final saved = ref.watch(userProfileProvider.select((p) => p?.photoPath));
  return pending == null ? saved : pending.path;
});

/// A photo file: from this phone, else downloaded and cached. Null when it
/// cannot be loaded now; the person's initial is shown then.
final photoBytesProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, path) async {
      final files = ref.watch(photoFilesProvider);
      try {
        final local = await files.read(path);
        if (local != null) return local;
        final bytes = await ref.watch(photoStorageProvider).download(path);
        await files.cache(path, bytes);
        return bytes;
      } on AppFailure {
        return null;
      }
    });

/// The list-size photo stored at [photoPath], or null while there is none.
Uint8List? watchPhotoThumbnail(WidgetRef ref, String? photoPath) =>
    photoPath == null
    ? null
    : ref.watch(photoBytesProvider(PhotoPath.thumbnailOf(photoPath))).value;

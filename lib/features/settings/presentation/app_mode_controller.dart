import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/app_mode.dart';
import '../../../core/error/error_reporter.dart';
import '../settings_di.dart';

/// Mode restored from storage before the first frame (set in `bootstrap()`).
final initialAppModeProvider = Provider<AppMode>((ref) => AppMode.yatri);

/// Current persona mode: Yatri or Abhibhavak. Persisted on every change.
class AppModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() => ref.watch(initialAppModeProvider);

  void setMode(AppMode mode) {
    if (state == mode) return;
    state = mode;
    // Persisting is best-effort: a storage failure must never block the UI.
    unawaited(
      ref.read(settingsRepositoryProvider).saveAppMode(mode).catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        ref
            .read(errorReporterProvider)
            .report(error, stackTrace, context: 'persist app mode');
      }),
    );
  }
}

final appModeProvider = NotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);

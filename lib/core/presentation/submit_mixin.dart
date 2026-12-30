import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error/app_failure.dart';
import '../error/error_mapper.dart';
import '../error/error_reporter.dart';

/// Busy / error handling for a form screen's submit action.
///
/// `await submit(() => repo.doThing())` shows the failure's user message in
/// [submitError], keeps [isSubmitting] true meanwhile (so buttons disable and
/// double taps are ignored) and reports unclassified errors. Returns true when
/// the action succeeded and the widget is still mounted.
mixin SubmitStateMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool isSubmitting = false;
  String? submitError;

  /// The failure behind [submitError], for screens that react to a specific
  /// reason (for example sending an unverified user to the code screen).
  AppFailure? submitFailure;

  Future<bool> submit(Future<void> Function() action) async {
    if (isSubmitting) return false;
    setState(() {
      isSubmitting = true;
      submitError = null;
      submitFailure = null;
    });
    try {
      await action();
      return mounted;
    } catch (error, stackTrace) {
      final failure = ErrorMapper.map(error);
      if (failure is UnexpectedFailure ||
          failure is TrackingFailure ||
          failure is LocalStorageFailure ||
          failure is ConfigurationFailure) {
        ref.read(errorReporterProvider).report(failure, stackTrace);
      }
      if (mounted) {
        setState(() {
          submitError = failure.userMessage;
          submitFailure = failure;
        });
      }
      return false;
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }
}

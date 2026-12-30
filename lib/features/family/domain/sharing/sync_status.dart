import '../../../../core/error/app_failure.dart';

/// What the upload engine is doing.
enum SyncState {
  /// Nothing waiting, or everything sent at the last attempt.
  idle,

  /// An upload is running.
  syncing,

  /// The server could not be reached; points are kept on the phone and the
  /// upload is retried (immediately when a network appears).
  offline,

  /// The server answered with an error; retried later with backoff.
  retrying,
}

/// Snapshot of the sync engine for the UI.
class SyncStatus {
  const SyncStatus({
    this.state = SyncState.idle,
    this.networkAvailable = true,
    this.lastSuccessAt,
    this.lastAttemptAt,
    this.nextAttemptAt,
    this.lastFailure,
    this.consecutiveFailures = 0,
  });

  final SyncState state;

  /// The phone reports a network connection (a hint, see ConnectivityMonitor).
  final bool networkAvailable;

  /// When a sync pass last completed without errors.
  final DateTime? lastSuccessAt;
  final DateTime? lastAttemptAt;

  /// When the next automatic retry is due, if one is scheduled.
  final DateTime? nextAttemptAt;
  final AppFailure? lastFailure;
  final int consecutiveFailures;

  SyncStatus copyWith({
    SyncState? state,
    bool? networkAvailable,
    DateTime? lastSuccessAt,
    DateTime? lastAttemptAt,
    DateTime? nextAttemptAt,
    bool clearNextAttempt = false,
    AppFailure? lastFailure,
    bool clearFailure = false,
    int? consecutiveFailures,
  }) => SyncStatus(
    state: state ?? this.state,
    networkAvailable: networkAvailable ?? this.networkAvailable,
    lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
    lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
    nextAttemptAt: clearNextAttempt
        ? null
        : (nextAttemptAt ?? this.nextAttemptAt),
    lastFailure: clearFailure ? null : (lastFailure ?? this.lastFailure),
    consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
  );
}

/// Outcome of one pass of the upload engine.
class SyncPassResult {
  const SyncPassResult({this.failure, this.moreWork = false});

  /// The first failure of the pass (other trips were still attempted).
  final AppFailure? failure;

  /// The pass stopped with work left (bounded batch count); run again soon.
  final bool moreWork;

  bool get ok => failure == null;
}

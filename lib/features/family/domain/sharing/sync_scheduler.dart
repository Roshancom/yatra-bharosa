import 'dart:async';
import 'dart:math';

import '../../../../core/error/app_failure.dart';
import '../../../../core/network/connectivity_monitor.dart';
import 'sync_status.dart';

/// Decides *when* the upload engine runs, and reports its [SyncStatus].
///
/// * New points: [requestSync] (debounced, so a burst of points is one pass).
/// * Failure: retry with exponential backoff and jitter, from [baseRetry]
///   doubling up to [maxRetry]. Retrying is safe at any time: the server
///   ignores point ids it already has.
/// * A network appears: retry at once and reset the backoff.
/// * No network: wait for one (still retrying every [maxRetry], because the
///   connectivity signal is only a hint).
/// * Safety net: a pass every [pollEvery] in case a trigger was missed.
/// Only one pass runs at a time.
class SyncScheduler {
  SyncScheduler({
    required this._sync,
    required this._connectivity,
    DateTime Function()? clock,
    Random? random,
    this.debounce = const Duration(seconds: 3),
    this.baseRetry = const Duration(seconds: 5),
    this.maxRetry = const Duration(minutes: 2),
    this.pollEvery = const Duration(minutes: 2),
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random();

  final Future<SyncPassResult> Function() _sync;
  final ConnectivityMonitor _connectivity;
  final DateTime Function() _clock;
  final Random _random;
  final Duration debounce;
  final Duration baseRetry;
  final Duration maxRetry;
  final Duration pollEvery;

  final _statuses = StreamController<SyncStatus>.broadcast();
  SyncStatus _status = const SyncStatus();
  StreamSubscription<bool>? _connectivitySub;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  Timer? _pollTimer;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  SyncStatus get status => _status;

  Stream<SyncStatus> get statuses => _statuses.stream;

  /// Starts listening for connectivity changes and runs a first pass (e.g.
  /// for points left from before an app restart).
  Future<void> start() async {
    _connectivitySub = _connectivity.changes.listen(_onConnectivity);
    _pollTimer = Timer.periodic(pollEvery, (_) {
      if (!_running && _retryTimer == null) unawaited(_attempt());
    });
    final online = await _connectivity.hasNetwork();
    if (_disposed) return;
    _emit(_status.copyWith(networkAvailable: online));
    await _attempt();
  }

  /// Asks for a pass: after [debounce], or at once when [immediate] (also
  /// skipping any backoff wait, e.g. the user tapped "Retry now").
  void requestSync({bool immediate = false}) {
    if (_disposed) return;
    _debounceTimer?.cancel();
    if (immediate) {
      _cancelRetry();
      unawaited(_attempt());
    } else {
      _debounceTimer = Timer(debounce, () => unawaited(_attempt()));
    }
  }

  void _onConnectivity(bool online) {
    _emit(_status.copyWith(networkAvailable: online));
    if (online) {
      // Back online: send what was kept on the phone right away.
      _emit(_status.copyWith(consecutiveFailures: 0));
      _cancelRetry();
      unawaited(_attempt());
    } else if (_retryTimer != null) {
      // No point retrying fast without any network.
      _schedule(maxRetry);
    }
  }

  Future<void> _attempt() async {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    _cancelRetry();
    try {
      do {
        _again = false;
        _emit(
          _status.copyWith(state: SyncState.syncing, lastAttemptAt: _clock()),
        );
        SyncPassResult result;
        try {
          result = await _sync();
        } on AppFailure catch (failure) {
          result = SyncPassResult(failure: failure);
        }
        if (_disposed) return;
        if (result.ok) {
          _emit(
            _status.copyWith(
              state: SyncState.idle,
              lastSuccessAt: _clock(),
              clearFailure: true,
              clearNextAttempt: true,
              consecutiveFailures: 0,
            ),
          );
          if (result.moreWork) _again = true;
        } else {
          _onFailure(result.failure!);
          _again = false;
        }
      } while (_again && !_disposed);
    } finally {
      _running = false;
    }
  }

  void _onFailure(AppFailure failure) {
    final failures = _status.consecutiveFailures + 1;
    // With no network at all, wait for one (the connectivity event retries
    // at once); still try now and then, since that signal is only a hint.
    final delay = _status.networkAvailable ? backoff(failures) : maxRetry;
    _emit(
      _status.copyWith(
        state: failure is NetworkFailure
            ? SyncState.offline
            : SyncState.retrying,
        lastFailure: failure,
        consecutiveFailures: failures,
      ),
    );
    _schedule(delay);
  }

  /// Delay before retry number [failures] (1-based): base · 2^(n-1), capped,
  /// with ±20 % jitter so many phones do not retry in lockstep.
  Duration backoff(int failures) {
    final exp = baseRetry * pow(2, min(failures - 1, 20)).toInt();
    final capped = exp > maxRetry ? maxRetry : exp;
    final jitter = 0.8 + _random.nextDouble() * 0.4;
    final ms = (capped.inMilliseconds * jitter).round();
    return Duration(milliseconds: min(ms, maxRetry.inMilliseconds));
  }

  void _schedule(Duration delay) {
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(_attempt());
    });
    _emit(_status.copyWith(nextAttemptAt: _clock().add(delay)));
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (_status.nextAttemptAt != null) {
      _emit(_status.copyWith(clearNextAttempt: true));
    }
  }

  void _emit(SyncStatus status) {
    _status = status;
    if (!_statuses.isClosed) _statuses.add(status);
  }

  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    _pollTimer?.cancel();
    unawaited(_connectivitySub?.cancel());
    unawaited(_statuses.close());
  }
}

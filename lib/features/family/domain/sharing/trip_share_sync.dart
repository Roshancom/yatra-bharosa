import 'dart:async';

import '../../../../core/error/app_failure.dart';
import '../../../trips/domain/entities/recorded_trip.dart';
import '../../../trips/domain/repositories/trip_share_store.dart';
import '../repositories/trip_sharing_remote.dart';
import 'sync_status.dart';

/// Result of the last sync attempt for one trip.
class ShareSyncReport {
  const ShareSyncReport({this.failure, required this.at});

  /// Why the last attempt did not finish, or null when it did.
  final AppFailure? failure;
  final DateTime at;

  bool get ok => failure == null;
}

/// Keeps the server in step with the traveller's sharing decisions.
///
/// Offline-first: the phone records every point locally whatever happens.
/// What the traveller decided (share, stop, trip ended) is saved locally
/// first and sent when the server can be reached, so "stop sharing" works
/// offline and is applied as soon as the phone is back online.
///
/// Per trip, [syncNow]:
///  * active, recording   -> upload pending points (oldest first, batches)
///  * active, trip ended  -> upload remaining points, then end the trip on
///                           the server; the family keeps seeing it as a past trip
///  * stop pending        -> revoke all access (no further uploads)
/// Points are marked uploaded only when the server returns their ids, and the
/// server ignores ids it already has, so retries never duplicate points.
class TripShareSync {
  TripShareSync({
    required this._store,
    required this._remote,
    DateTime Function()? clock,
    this.batchSize = 200,
    this.maxBatchesPerTrip = 25,
  }) : _clock = clock ?? DateTime.now;

  final TripShareStore _store;
  final TripSharingRemote _remote;
  final DateTime Function() _clock;
  final int batchSize;

  /// Bounds one pass so a long offline backlog does not block other trips.
  final int maxBatchesPerTrip;

  final _reports = <String, ShareSyncReport>{};
  final _reportController =
      StreamController<Map<String, ShareSyncReport>>.broadcast();
  Future<SyncPassResult>? _running;
  bool _again = false;

  /// Last result per trip id.
  Map<String, ShareSyncReport> get reports => Map.unmodifiable(_reports);

  Stream<Map<String, ShareSyncReport>> get reportChanges =>
      _reportController.stream;

  /// Shares [trip] with [guardianIds]. Needs the server: access is granted
  /// only once the server has validated every family link. The trip keeps
  /// recording locally whether or not this succeeds.
  Future<void> startSharing(RecordedTrip trip, Set<String> guardianIds) async {
    if (guardianIds.isEmpty) {
      throw const ValidationFailure(
        'YB_INVALID_GUARDIANS',
        'YB_INVALID_GUARDIANS',
      );
    }
    if (trip.phase == TripPhase.completed) {
      throw const ValidationFailure('YB_TRIP_ENDED', 'YB_TRIP_ENDED');
    }
    await _remote.shareTrip(trip, guardianIds);
    await _store.setShareState(
      trip.id,
      ShareState.active,
      shareWith: guardianIds,
    );
    unawaited(syncNow());
  }

  /// Stops sharing: recorded locally at once, sent now or when back online.
  Future<void> stopSharing(String tripId) async {
    await _store.setShareState(tripId, ShareState.stopPending);
    await syncNow();
  }

  /// True when no trip has sharing work left that the server has not
  /// confirmed (used before signing out).
  Future<bool> isSettled() async => (await _store.tripsWithShareWork()).every(
    (t) => t.shareState == ShareState.active && t.phase != TripPhase.completed,
  );

  /// Runs one pass over every trip with sharing work. Calls made while a pass
  /// runs are merged into one more pass and get its result.
  Future<SyncPassResult> syncNow() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    final run = _loop();
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Future<SyncPassResult> _loop() async {
    AppFailure? failure;
    var moreWork = false;
    do {
      _again = false;
      failure = null;
      moreWork = false;
      List<RecordedTrip> trips;
      try {
        trips = await _store.tripsWithShareWork();
      } on AppFailure catch (f) {
        return SyncPassResult(failure: f);
      }
      for (final trip in trips) {
        final result = await _syncTrip(trip);
        failure ??= result.failure;
        moreWork = moreWork || result.moreWork;
      }
    } while (_again);
    return SyncPassResult(failure: failure, moreWork: moreWork);
  }

  Future<SyncPassResult> _syncTrip(RecordedTrip trip) async {
    var moreWork = false;
    try {
      switch (trip.shareState) {
        case ShareState.active || ShareState.endPending:
          final drained = await _uploadPending(trip.id);
          moreWork = !drained;
          // The server is told the trip ended only after its last points.
          final ended =
              trip.phase == TripPhase.completed ||
              trip.shareState == ShareState.endPending;
          if (ended && drained) await _end(trip);
        case ShareState.stopPending:
          // Always revoke first: ending a trip leaves its guardians access.
          await _remote.stopSharing(trip.id);
          if (trip.phase == TripPhase.completed) {
            await _end(trip);
          } else {
            await _store.setShareState(trip.id, ShareState.stopped);
          }
        case ShareState.none || ShareState.stopped:
          break;
      }
      _report(trip.id, null);
      return SyncPassResult(moreWork: moreWork);
    } on NotFoundFailure catch (failure) {
      // The server has no such trip for this account (never created, or it
      // belongs to an account no longer signed in): nothing is shared, and
      // nothing is left to retry.
      await _store.setShareState(trip.id, ShareState.stopped);
      _report(trip.id, failure);
      return const SyncPassResult();
    } on AppFailure catch (failure) {
      // Whatever the server confirmed before the failure stays confirmed;
      // the rest is retried by the scheduler.
      _report(trip.id, failure);
      return SyncPassResult(failure: failure);
    }
  }

  Future<void> _end(RecordedTrip trip) async {
    await _remote.endTrip(
      trip.id,
      trip.endedAt ?? _clock(),
      arrived: !trip.isIncomplete,
    );
    await _store.setShareState(trip.id, ShareState.stopped);
  }

  /// Uploads pending points, oldest first; true when none are left, false
  /// when [maxBatchesPerTrip] was reached with points still waiting.
  Future<bool> _uploadPending(String tripId) async {
    for (var i = 0; i < maxBatchesPerTrip; i++) {
      final batch = await _store.pendingPoints(tripId, limit: batchSize);
      if (batch.isEmpty) return true;
      final stored = await _remote.uploadPoints(tripId, batch);
      final confirmed = [
        for (final p in batch)
          if (stored.contains(p.id)) p.id,
      ];
      final rejected = [
        for (final p in batch)
          if (!stored.contains(p.id)) p.id,
      ];
      // Points the server refused as invalid (e.g. a clock far ahead) are set
      // aside so they never block the points recorded after them.
      await _store.markPointsUploaded(
        tripId,
        confirmed,
        _clock(),
        rejectedIds: rejected,
      );
      if (batch.length < batchSize) return true;
    }
    return false;
  }

  void _report(String tripId, AppFailure? failure) {
    _reports[tripId] = ShareSyncReport(failure: failure, at: _clock());
    if (!_reportController.isClosed) _reportController.add(reports);
  }

  void dispose() => _reportController.close();
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../services/background_tracking_service.dart';
import '../services/connectivity_sync_service.dart';
import '../services/local_trip_storage.dart';
import '../services/sos_emergency_service.dart';
import 'models.dart';
import 'trip_repository.dart';

/// Repository provider (swap [MockTripRepository] with Firebase-backed impl later).
final tripRepositoryProvider = Provider<TripRepository>((ref) {
  return MockTripRepository();
});

/// Local persistence service for offline telemetry queue and completed trips.
final localTripStorageProvider = Provider<LocalTripStorage>((ref) {
  return InMemoryTripStorage();
});

final remoteTripGatewayProvider = Provider<RemoteTripGateway>((ref) {
  return MockRemoteTripGateway();
});

final smsFallbackGatewayProvider = Provider<SmsFallbackGateway>((ref) {
  return MockSmsFallbackGateway();
});

final connectivitySyncServiceProvider = Provider<ConnectivitySyncService>((ref) {
  return ConnectivitySyncService(
    storage: ref.read(localTripStorageProvider),
    remoteGateway: ref.read(remoteTripGatewayProvider),
    smsGateway: ref.read(smsFallbackGatewayProvider),
  );
});

final backgroundTrackingServiceProvider =
    Provider<BackgroundTrackingService>((ref) {
  final service = LocalBackgroundTrackingService();
  ref.onDispose(service.dispose);
  return service;
});

final sosEmergencyServiceProvider = Provider<SosEmergencyService>((ref) {
  return SosEmergencyService(
    smsGateway: ref.read(smsFallbackGatewayProvider),
    remoteGateway: ref.read(remoteTripGatewayProvider),
  );
});

/// Current persona mode: Yatri or Abhibhavak.
class AppModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() => AppMode.yatri;

  void setMode(AppMode mode) {
    state = mode;
  }
}

final appModeProvider = NotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);

/// Current user profile; null until user completes Create Profile or signs in.
class UserProfileNotifier extends Notifier<UserProfile?> {
  @override
  UserProfile? build() => null;

  void saveProfile(UserProfile profile) {
    state = profile;
  }

  void loadExistingProfile() {
    state = ref.read(tripRepositoryProvider).getDefaultProfile();
  }

  void signOut() {
    state = null;
  }
}

final userProfileProvider = NotifierProvider<UserProfileNotifier, UserProfile?>(
  UserProfileNotifier.new,
);

/// List of saved relatives / guardians.
class GuardiansNotifier extends Notifier<List<Guardian>> {
  @override
  List<Guardian> build() {
    return ref.read(tripRepositoryProvider).getRelatives();
  }

  void addGuardian({
    required String name,
    required String phoneNumber,
    String relation = 'Family',
  }) {
    final trimmedName = name.trim();
    final trimmedPhone = phoneNumber.trim();
    if (trimmedName.isEmpty || trimmedPhone.isEmpty) return;
    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final colors = [AppColors.teal, AppColors.navy, AppColors.avatarMuted];
    final next = Guardian(
      id: id,
      name: trimmedName,
      relation: relation.trim().isEmpty ? 'Family' : relation.trim(),
      phoneNumber: trimmedPhone,
      avatarColor: colors[state.length % colors.length],
    );
    state = [...state, next];
    ref.read(selectedGuardianIdsProvider.notifier).select(id);
  }
}

final guardiansProvider = NotifierProvider<GuardiansNotifier, List<Guardian>>(
  GuardiansNotifier.new,
);

/// Selected guardian IDs for the next/current Yatri trip (Sunita & Rajan by default).
class SelectedGuardianIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {'sunita', 'rajan'};

  void toggle(String id) {
    if (state.contains(id)) {
      state = {...state}..remove(id);
    } else {
      state = {...state, id};
    }
  }

  void select(String id) {
    state = {...state, id};
  }
}

final selectedGuardianIdsProvider =
    NotifierProvider<SelectedGuardianIdsNotifier, Set<String>>(
  SelectedGuardianIdsNotifier.new,
);

/// Selected origin city on Start Travel screen (defaults to profile city / Kathmandu).
class SelectedOriginNotifier extends Notifier<String> {
  @override
  String build() {
    final profile = ref.watch(userProfileProvider);
    return (profile != null && profile.city.trim().isNotEmpty)
        ? profile.city.trim()
        : 'Kathmandu';
  }

  void setOrigin(String city) {
    state = city;
  }
}

final selectedOriginProvider =
    NotifierProvider<SelectedOriginNotifier, String>(
  SelectedOriginNotifier.new,
);

/// Selected destination city on Start Travel screen (Pokhara by default to match screenshot).
class SelectedDestinationNotifier extends Notifier<String> {
  @override
  String build() => 'Pokhara';

  void setDestination(String city) {
    state = city;
  }
}

final selectedDestinationProvider =
    NotifierProvider<SelectedDestinationNotifier, String>(
  SelectedDestinationNotifier.new,
);

/// Currently active Yatri trip (null when not traveling) wired to background
/// tracking, connectivity-aware sync, and SOS services.
class ActiveTripNotifier extends Notifier<ActiveTrip?> {
  StreamSubscription<BackgroundLocationSample>? _subscription;

  @override
  ActiveTrip? build() {
    ref.onDispose(() {
      unawaited(_subscription?.cancel());
    });
    return null;
  }

  void startTrip({
    required String origin,
    required String destination,
    required List<Guardian> guardians,
  }) {
    final repo = ref.read(tripRepositoryProvider);
    final tracking = ref.read(backgroundTrackingServiceProvider);
    final trip = repo.buildActiveTrip(
      origin: origin,
      destination: destination,
      guardians: guardians,
    );
    state = trip;

    unawaited(_subscription?.cancel());
    _subscription = tracking.samples.listen(_handleSample);
    unawaited(
      tracking.start(
        initialTravelledKm: trip.travelledKm,
        totalDistanceKm: trip.totalDistanceKm,
        initialSpeedKmh: trip.speedKmh,
        initialBatteryPercent: trip.batteryPercent,
      ),
    );
  }

  Future<void> simulateProgressStep({int kmStep = 14}) async {
    if (state == null) return;
    final tracking = ref.read(backgroundTrackingServiceProvider);
    final sample = tracking.stepForward(kmStep: kmStep);
    await _handleSample(sample);
  }

  Future<void> _handleSample(BackgroundLocationSample sample) async {
    final current = state;
    if (current == null || !ref.mounted) return;

    final syncService = ref.read(connectivitySyncServiceProvider);
    final eval = TripProgressEvaluator.evaluate(
      trip: current,
      travelledKm: sample.travelledKm,
      batteryPercent: sample.batteryPercent,
      channel: current.connectivity,
      now: sample.recordedAt,
    );

    final nextCheckpointName =
        eval.checkpoints.lastWhere(
          (c) => c.status == CheckpointStatus.passed,
          orElse: () => eval.checkpoints.first,
        ).name;

    final packet = OfflineSyncPacket(
      id: 'pkt-${sample.recordedAt.millisecondsSinceEpoch}',
      tripId: current.id,
      travelledKm: sample.travelledKm,
      speedKmh: sample.speedKmh,
      batteryPercent: sample.batteryPercent,
      checkpointName: nextCheckpointName,
      recordedAtLabel: TripProgressEvaluator.formatTimeLabel(sample.recordedAt),
      synced: current.connectivity == ConnectivityChannel.online,
    );

    final updatedTrip = current.copyWith(
      travelledKm: sample.travelledKm,
      speedKmh: sample.speedKmh,
      batteryPercent: sample.batteryPercent,
      checkpoints: eval.checkpoints,
      events: [...eval.events, ...current.events],
    );

    final syncResult = await syncService.dispatchTelemetry(
      trip: updatedTrip,
      packet: packet,
    );

    if (!ref.mounted || state == null) return;
    state = updatedTrip.copyWith(
      pendingSyncQueue: syncResult.queue,
      lastSyncedLabel: syncResult.syncedToCloud
          ? TripProgressEvaluator.formatTimeLabel(sample.recordedAt)
          : updatedTrip.lastSyncedLabel,
    );
  }

  Future<void> setConnectivity(ConnectivityChannel channel) async {
    final current = state;
    if (current == null || current.connectivity == channel || !ref.mounted) {
      return;
    }

    final now = DateTime.now();
    final timeLabel = TripProgressEvaluator.formatTimeLabel(now);
    final syncService = ref.read(connectivitySyncServiceProvider);

    if (channel == ConnectivityChannel.online) {
      final flushedQueue = await syncService.flushPendingQueue(current);
      if (!ref.mounted || state == null) return;
      final syncedEvents = [
        for (final ev in state!.events) ev.copyWith(synced: true),
      ];
      state = state!.copyWith(
        connectivity: channel,
        pendingSyncQueue: flushedQueue,
        events: [
          TripNotificationEvent(
            id: 'ev-online-${now.millisecondsSinceEpoch}',
            type: TripEventType.checkpointCrossed,
            title: 'Connection restored',
            message: 'Offline journey data synchronized with cloud.',
            timestampLabel: timeLabel,
            channel: ConnectivityChannel.online,
            synced: true,
          ),
          ...syncedEvents,
        ],
        lastSyncedLabel: timeLabel,
      );
      return;
    }

    final event = channel == ConnectivityChannel.smsFallback
        ? TripNotificationEvent(
            id: 'ev-sms-${now.millisecondsSinceEpoch}',
            type: TripEventType.smsDispatched,
            title: 'SMS fallback active',
            message: 'Mobile data unavailable. Updates queued via SMS gateway.',
            timestampLabel: timeLabel,
            channel: ConnectivityChannel.smsFallback,
            synced: false,
          )
        : TripNotificationEvent(
            id: 'ev-offline-${now.millisecondsSinceEpoch}',
            type: TripEventType.networkUnavailable,
            title: 'Network unavailable',
            message:
                'Storing location updates locally until connectivity returns.',
            timestampLabel: timeLabel,
            channel: ConnectivityChannel.offlineBuffered,
            synced: false,
          );

    state = current.copyWith(
      connectivity: channel,
      events: [event, ...current.events],
    );
  }

  void toggleDelayedStatus() {
    final current = state;
    if (current == null) return;
    final nextDelayed = !current.isDelayed;
    final now = DateTime.now();
    final timeLabel = TripProgressEvaluator.formatTimeLabel(now);

    final updatedCheckpoints = [
      for (final cp in current.checkpoints)
        if (cp.status == CheckpointStatus.current && nextDelayed)
          cp.copyWith(status: CheckpointStatus.delayed)
        else if (cp.status == CheckpointStatus.delayed && !nextDelayed)
          cp.copyWith(status: CheckpointStatus.current)
        else
          cp,
    ];

    final nextCpName = current.nextCheckpoint?.name ??
        current.currentCheckpoint?.name ??
        current.destination;

    state = current.copyWith(
      isDelayed: nextDelayed,
      checkpoints: updatedCheckpoints,
      events: nextDelayed
          ? [
              TripNotificationEvent(
                id: 'ev-delay-${now.millisecondsSinceEpoch}',
                type: TripEventType.delayedCheckpoint,
                title: 'Delayed checkpoint',
                message: 'Arrival at $nextCpName is delayed due to highway traffic.',
                timestampLabel: timeLabel,
                channel: current.connectivity,
                synced: current.connectivity == ConnectivityChannel.online,
              ),
              ...current.events,
            ]
          : current.events,
    );
  }

  Future<void> triggerSos({
    String note = 'Traveler requested immediate emergency assistance.',
  }) async {
    final current = state;
    if (current == null || !ref.mounted) return;
    final profile = ref.read(userProfileProvider);
    final sosService = ref.read(sosEmergencyServiceProvider);
    final sosEvent = await sosService.triggerSos(
      trip: current,
      profile: profile,
      note: note,
    );
    if (!ref.mounted || state == null) return;
    state = state!.copyWith(
      isSosActive: true,
      events: [sosEvent, ...state!.events],
    );
  }

  void resolveSos() {
    final current = state;
    if (current == null || !current.isSosActive) return;
    state = current.copyWith(isSosActive: false);
  }

  void endTrip() {
    final current = state;
    final tracking = ref.read(backgroundTrackingServiceProvider);
    final storage = ref.read(localTripStorageProvider);
    final profile = ref.read(userProfileProvider);

    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(tracking.stop());

    if (current != null) {
      final nowLabel = TripProgressEvaluator.formatTimeLabel(DateTime.now());
      storage.appendYatriHistory(
        TripHistoryRecord(
          id: 'yt-${DateTime.now().millisecondsSinceEpoch}',
          personName: profile?.fullName ?? 'Yatri',
          route: current.routeTitle,
          dateLabel: 'Today · Completed $nowLabel',
          distanceKm: current.travelledKm > 0
              ? current.travelledKm
              : current.totalDistanceKm,
        ),
      );
      ref.invalidate(yatriHistoryProvider);
    }

    state = null;
  }
}

final activeTripProvider = NotifierProvider<ActiveTripNotifier, ActiveTrip?>(
  ActiveTripNotifier.new,
);

/// Followed Yatris shown in Abhibhavak mode, reflecting live active trip updates.
final followedYatrisProvider = Provider<List<FollowedYatri>>((ref) {
  final base = ref.read(tripRepositoryProvider).getFollowedYatris();
  final activeTrip = ref.watch(activeTripProvider);
  final profile = ref.watch(userProfileProvider);
  if (activeTrip == null) return base;

  final yatriName = profile?.fullName.split(' ').first ?? 'Sita';
  final currentCp = activeTrip.currentCheckpoint?.name ?? activeTrip.origin;
  final liveEntry = FollowedYatri(
    id: 'sita',
    name: yatriName,
    phoneNumber: profile?.phoneNumber ?? '+977 9841112233',
    avatarColor: AppColors.teal,
    status: TripStatus.live,
    origin: activeTrip.origin,
    destination: activeTrip.destination,
    totalDistanceKm: activeTrip.totalDistanceKm,
    travelledKm: activeTrip.travelledKm,
    speedKmh: activeTrip.speedKmh,
    expectedArrival: activeTrip.expectedArrival,
    lastUpdateText: activeTrip.connectivity == ConnectivityChannel.offlineBuffered
        ? 'Offline (${activeTrip.unsyncedCount} buffered) · near $currentCp'
        : 'Last update: ${activeTrip.lastSyncedLabel} · near $currentCp',
    batteryPercent: activeTrip.batteryPercent,
    connectivity: activeTrip.connectivity,
    isSosActive: activeTrip.isSosActive,
    checkpoints: activeTrip.checkpoints,
    events: activeTrip.events,
    trackingLink: activeTrip.trackingLink,
  );

  return [
    liveEntry,
    ...base.where((y) => y.id != 'sita'),
  ];
});

final yatriHistoryProvider = Provider<List<TripHistoryRecord>>((ref) {
  final saved = ref.watch(localTripStorageProvider).getSavedYatriHistory();
  final base = ref.read(tripRepositoryProvider).getYatriPastTrips();
  return [...saved, ...base];
});

final abhibhavakHistoryProvider = Provider<List<TripHistoryRecord>>((ref) {
  return ref.read(tripRepositoryProvider).getAbhibhavakHistory();
});

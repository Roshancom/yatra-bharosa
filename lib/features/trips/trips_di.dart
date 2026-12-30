import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_providers.dart';
import '../../core/di/demo_binding.dart';
import '../../core/error/error_reporter.dart';
import '../auth/presentation/controllers/session_controller.dart';
import '../places/places_di.dart';
import 'data/demo/demo_trip_gateways.dart';
import 'data/demo/demo_trip_repository.dart';
import 'data/demo/in_memory_trip_storage.dart';
import 'data/device/browser_location_service.dart';
import 'data/device/browser_tracking_service.dart';
import 'data/device/foreground_tracking_service.dart';
import 'data/device/geolocator_location_service.dart';
import 'data/local/drift_recorded_trip_repository.dart';
import 'domain/repositories/local_trip_storage.dart';
import 'domain/repositories/recorded_trip_repository.dart';
import 'domain/repositories/trip_repository.dart';
import 'domain/services/connectivity_sync_service.dart';
import 'domain/services/location_service.dart';
import 'domain/services/tracking_service.dart';
import 'domain/tracking/trip_tracking_coordinator.dart';
import 'domain/services/sos_emergency_service.dart';
import 'domain/services/trip_gateways.dart';

// Composition root for the trips feature: binds domain contracts to
// implementations. Screens and controllers depend only on these providers.

// --- GPS trip recording (real; roadmap P5/P6) -------------------------------

/// The signed-in traveller's recorded trips, stored on the phone.
final recordedTripRepositoryProvider = Provider<RecordedTripRepository>(
  (ref) => DriftRecordedTripRepository.forOwner(
    ref.watch(appDatabaseProvider),
    ownerId: ref.watch(authUserProvider.select((user) => user?.id)),
  ),
);

/// Every trip on the phone, whoever recorded it. Only for keeping the
/// background tracker consistent (one GPS recorder per phone), never for
/// showing trips.
final deviceTripRepositoryProvider = Provider<RecordedTripRepository>(
  (ref) => DriftRecordedTripRepository.device(ref.watch(appDatabaseProvider)),
);

final locationServiceProvider = Provider<LocationService>(
  (ref) => kIsWeb
      ? const BrowserLocationService()
      : const GeolocatorLocationService(),
);

/// Android records in a foreground service; a browser can only record in the
/// open page.
final trackingServiceProvider = Provider<TrackingServiceController>((ref) {
  if (!kIsWeb) return ForegroundTrackingService();
  final service = BrowserTrackingService(
    repository: ref.watch(deviceTripRepositoryProvider),
    location: ref.watch(locationServiceProvider),
    newId: DriftRecordedTripRepository.newPointId,
    onError: (error, stack) => ref
        .read(errorReporterProvider)
        .report(error, stack, context: 'record trip in browser'),
  );
  ref.onDispose(service.dispose);
  return service;
});

final tripTrackingCoordinatorProvider = Provider<TripTrackingCoordinator>(
  (ref) => TripTrackingCoordinator(
    repository: ref.watch(recordedTripRepositoryProvider),
    location: ref.watch(locationServiceProvider),
    tracker: ref.watch(trackingServiceProvider),
  ),
);

/// Coordinator over all trips on the phone, used to reconcile the tracker at
/// start-up before (or without) a signed-in session.
final deviceTripCoordinatorProvider = Provider<TripTrackingCoordinator>(
  (ref) => TripTrackingCoordinator(
    repository: ref.watch(deviceTripRepositoryProvider),
    location: ref.watch(locationServiceProvider),
    tracker: ref.watch(trackingServiceProvider),
  ),
);

// --- Demo bindings for features of later phases -----------------------------

/// Demo route catalogue, still used by the Abhibhavak (following) demo and
/// the Start Travel route hint until P4/P8.
final tripRepositoryProvider = Provider<TripRepository>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Trips',
    phase: 'P5',
    demo: () => DemoTripRepository(ref.watch(placeRepositoryProvider)),
  ),
);

/// Offline telemetry queue of the demo sync service (replaced in P7 by the
/// `sync_status` columns of the recorded-trip tables).
final localTripStorageProvider = Provider<LocalTripStorage>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Offline trip storage',
    phase: 'P5',
    demo: InMemoryTripStorage.new,
  ),
);

final remoteTripGatewayProvider = Provider<RemoteTripGateway>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Cloud sync',
    phase: 'P7',
    demo: DemoRemoteTripGateway.new,
  ),
);

final smsFallbackGatewayProvider = Provider<SmsFallbackGateway>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'SMS fallback',
    phase: 'P10',
    demo: DemoSmsFallbackGateway.new,
  ),
);

final connectivitySyncServiceProvider = Provider<ConnectivitySyncService>(
  (ref) => ConnectivitySyncService(
    storage: ref.watch(localTripStorageProvider),
    remoteGateway: ref.watch(remoteTripGatewayProvider),
    smsGateway: ref.watch(smsFallbackGatewayProvider),
  ),
);

final sosEmergencyServiceProvider = Provider<SosEmergencyService>(
  (ref) => SosEmergencyService(
    smsGateway: ref.watch(smsFallbackGatewayProvider),
    remoteGateway: ref.watch(remoteTripGatewayProvider),
  ),
);

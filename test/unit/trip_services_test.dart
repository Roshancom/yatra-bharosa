import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/features/auth/domain/entities/user_profile.dart';
import 'package:yatra_bharosa/features/guardians/data/demo/demo_guardian_repository.dart';
import 'package:yatra_bharosa/features/places/data/demo/demo_place_repository.dart';
import 'package:yatra_bharosa/features/trips/data/demo/demo_trip_gateways.dart';
import 'package:yatra_bharosa/features/trips/data/demo/demo_trip_repository.dart';
import 'package:yatra_bharosa/features/trips/data/demo/in_memory_trip_storage.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/offline_sync_packet.dart';
import 'package:yatra_bharosa/features/trips/domain/entities/trip_enums.dart';
import 'package:yatra_bharosa/features/trips/domain/services/connectivity_sync_service.dart';
import 'package:yatra_bharosa/features/trips/domain/services/sos_emergency_service.dart';
import 'package:yatra_bharosa/features/trips/domain/services/trip_progress_evaluator.dart';

void main() {
  group('ConnectivitySyncService', () {
    test('buffers telemetry offline and flushes when online returns', () async {
      final storage = InMemoryTripStorage();
      final sms = DemoSmsFallbackGateway();
      final remote = DemoRemoteTripGateway();
      final syncService = ConnectivitySyncService(
        storage: storage,
        remoteGateway: remote,
        smsGateway: sms,
      );

      final repo = DemoTripRepository(DemoPlaceRepository());
      final trip = repo
          .buildActiveTrip(
            origin: 'Kathmandu',
            destination: 'Pokhara',
            guardians: DemoGuardianRepository()
                .getSavedGuardians()
                .take(2)
                .toList(),
          )
          .copyWith(connectivity: ConnectivityChannel.offlineBuffered);

      const packet = OfflineSyncPacket(
        id: 'pkt-1',
        tripId: 'YB-KAT-POK-101',
        travelledKm: 105,
        speedKmh: 50,
        batteryPercent: 78,
        checkpointName: 'Mugling',
        recordedAtLabel: '1:15 PM',
      );

      final offlineResult = await syncService.dispatchTelemetry(
        trip: trip,
        packet: packet,
      );
      expect(offlineResult.syncedToCloud, isFalse);
      expect(offlineResult.queue.length, 1);
      expect(offlineResult.queue.first.synced, isFalse);

      final flushed = await syncService.flushPendingQueue(
        trip.copyWith(connectivity: ConnectivityChannel.online),
      );
      expect(flushed.length, 1);
      expect(flushed.first.synced, isTrue);
    });

    test('dispatches compact SMS payload during SMS fallback mode', () async {
      final storage = InMemoryTripStorage();
      final sms = DemoSmsFallbackGateway();
      final syncService = ConnectivitySyncService(
        storage: storage,
        remoteGateway: DemoRemoteTripGateway(),
        smsGateway: sms,
      );

      final repo = DemoTripRepository(DemoPlaceRepository());
      final trip = repo
          .buildActiveTrip(
            origin: 'Kathmandu',
            destination: 'Pokhara',
            guardians: DemoGuardianRepository()
                .getSavedGuardians()
                .take(2)
                .toList(),
          )
          .copyWith(connectivity: ConnectivityChannel.smsFallback);

      const packet = OfflineSyncPacket(
        id: 'pkt-2',
        tripId: 'YB-KAT-POK-101',
        travelledKm: 112,
        speedKmh: 46,
        batteryPercent: 60,
        checkpointName: 'Mugling',
        recordedAtLabel: '1:30 PM',
      );

      final result = await syncService.dispatchTelemetry(
        trip: trip,
        packet: packet,
      );
      expect(result.sentViaSms, isTrue);
      expect(sms.sentMessages.length, 1);
      expect(sms.sentMessages.first, contains('Mugling|112km|46kmh|BAT:60%'));
    });
  });

  group('TripProgressEvaluator & SosEmergencyService', () {
    test('detects crossed checkpoint and low battery alert', () {
      final repo = DemoTripRepository(DemoPlaceRepository());
      final trip = repo.buildActiveTrip(
        origin: 'Kathmandu',
        destination: 'Pokhara',
        guardians: DemoGuardianRepository()
            .getSavedGuardians()
            .take(1)
            .toList(),
      );

      // Mugling is at index 2 (100 km for 200 km Pokhara route)
      final eval = TripProgressEvaluator.evaluate(
        trip: trip,
        travelledKm: 105,
        batteryPercent: 12,
        channel: ConnectivityChannel.online,
        now: DateTime(2026, 12, 11, 13, 30),
      );

      expect(eval.newlyCrossed.map((c) => c.name), contains('Mugling'));
      expect(
        eval.events.map((e) => e.type),
        containsAll([
          TripEventType.checkpointCrossed,
          TripEventType.lowBattery,
        ]),
      );
    });

    test(
      'triggers SOS and dispatches SMS to guardians and emergency contact',
      () async {
        final sms = DemoSmsFallbackGateway();
        final sosService = SosEmergencyService(
          smsGateway: sms,
          remoteGateway: DemoRemoteTripGateway(),
        );
        final repo = DemoTripRepository(DemoPlaceRepository());
        final trip = repo.buildActiveTrip(
          origin: 'Kathmandu',
          destination: 'Pokhara',
          guardians: DemoGuardianRepository()
              .getSavedGuardians()
              .take(2)
              .toList(),
        );
        const profile = UserProfile(
          id: 'user-1',
          fullName: 'Sita Sharma',
          phoneNumber: '+977 9841000000',
          city: 'Kathmandu',
          emergencyContact: '+977 9800000000',
        );

        final event = await sosService.triggerSos(trip: trip, profile: profile);
        expect(event.type, TripEventType.sosTriggered);
        expect(sms.sentMessages.length, 1);
        expect(
          sms.sentMessages.first,
          contains('SOS YATRA BHAROSA|Sita Sharma'),
        );
        expect(sms.sentMessages.first, contains('+977 9800000000'));
      },
    );
  });
}

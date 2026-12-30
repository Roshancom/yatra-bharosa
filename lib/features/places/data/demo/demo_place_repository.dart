import '../../domain/entities/nepal_destination.dart';
import '../../domain/repositories/place_repository.dart';

/// DEMO ONLY: returns fixed sample data from the v1 prototype. Selected only
/// when `USE_DEMO_DATA=true` (see `core/config/app_env.dart`) and replaced by a
/// Supabase/Drift implementation in roadmap phase P5.
///
/// The coordinates below are prototype sample values and must not be used in
/// production (CLAUDE.md rule 2); P2 seeds verified data into Supabase.
class DemoPlaceRepository implements PlaceRepository {
  @override
  List<NepalDestination> getDestinations() {
    return const [
      NepalDestination(
        city: 'Kathmandu',
        distanceFromKathmanduKm: 0,
        estimatedArrival: 'Origin',
        latitude: 27.7172,
        longitude: 85.3240,
        checkpoints: ['Thankot', 'Nagdhunga'],
      ),
      NepalDestination(
        city: 'Pokhara',
        distanceFromKathmanduKm: 200,
        estimatedArrival: '5:30 PM',
        latitude: 28.2096,
        longitude: 83.9856,
        checkpoints: ['Thankot', 'Mugling', 'Dumre', 'Pokhara'],
      ),
      NepalDestination(
        city: 'Chitwan',
        distanceFromKathmanduKm: 165,
        estimatedArrival: '4:45 PM',
        latitude: 27.5291,
        longitude: 84.3542,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Chitwan'],
      ),
      NepalDestination(
        city: 'Butwal',
        distanceFromKathmanduKm: 255,
        estimatedArrival: '7:10 PM',
        latitude: 27.7006,
        longitude: 83.4484,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Butwal'],
      ),
      NepalDestination(
        city: 'Hetauda',
        distanceFromKathmanduKm: 130,
        estimatedArrival: '3:50 PM',
        latitude: 27.4287,
        longitude: 85.0322,
        checkpoints: ['Thankot', 'Naubise', 'Palung', 'Hetauda'],
      ),
      NepalDestination(
        city: 'Janakpur',
        distanceFromKathmanduKm: 225,
        estimatedArrival: '6:15 PM',
        latitude: 26.7271,
        longitude: 85.9407,
        checkpoints: ['Dhulikhel', 'Nepalthok', 'Bardibas', 'Janakpur'],
      ),
      NepalDestination(
        city: 'Biratnagar',
        distanceFromKathmanduKm: 395,
        estimatedArrival: '9:30 PM',
        latitude: 26.4525,
        longitude: 87.2718,
        checkpoints: [
          'Dhulikhel',
          'Bardibas',
          'Lahan',
          'Itahari',
          'Biratnagar',
        ],
      ),
      NepalDestination(
        city: 'Dharan',
        distanceFromKathmanduKm: 380,
        estimatedArrival: '9:00 PM',
        latitude: 26.8065,
        longitude: 87.2846,
        checkpoints: ['Dhulikhel', 'Bardibas', 'Lahan', 'Dharan'],
      ),
      NepalDestination(
        city: 'Lumbini',
        distanceFromKathmanduKm: 280,
        estimatedArrival: '7:45 PM',
        latitude: 27.4698,
        longitude: 83.2757,
        checkpoints: ['Thankot', 'Mugling', 'Narayanghat', 'Butwal', 'Lumbini'],
      ),
      NepalDestination(
        city: 'Nepalgunj',
        distanceFromKathmanduKm: 515,
        estimatedArrival: '11:30 PM',
        latitude: 28.0500,
        longitude: 81.6167,
        checkpoints: ['Mugling', 'Butwal', 'Lamahi', 'Kohalpur', 'Nepalgunj'],
      ),
    ];
  }
}

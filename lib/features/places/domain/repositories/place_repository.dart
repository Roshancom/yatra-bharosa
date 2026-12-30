import '../entities/nepal_destination.dart';

/// Source of selectable places (cities and highway hubs).
///
/// Production data comes from the seeded `places`/`routes` tables cached in
/// Drift (DATABASE_DESIGN.md §3.4), never from coordinates in Dart source.
abstract interface class PlaceRepository {
  List<NepalDestination> getDestinations();
}

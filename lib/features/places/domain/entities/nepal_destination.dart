/// Searchable Nepal highway/intercity destination.
class NepalDestination {
  const NepalDestination({
    required this.city,
    required this.distanceFromKathmanduKm,
    required this.estimatedArrival,
    required this.latitude,
    required this.longitude,
    this.checkpoints = const [],
  });

  final String city;
  final int distanceFromKathmanduKm;
  final String estimatedArrival;
  final double latitude;
  final double longitude;
  final List<String> checkpoints;
}

/// Completed trip record for Yatri My trips / Abhibhavak History tabs.
class TripHistoryRecord {
  const TripHistoryRecord({
    required this.id,
    required this.personName,
    required this.route,
    required this.dateLabel,
    required this.distanceKm,
  });

  final String id;
  final String personName;
  final String route;
  final String dateLabel;
  final int distanceKm;
}

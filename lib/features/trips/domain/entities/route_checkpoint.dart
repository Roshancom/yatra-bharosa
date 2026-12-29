import 'trip_enums.dart';

/// A predefined highway checkpoint along a Nepal intercity route.
class RouteCheckpoint {
  const RouteCheckpoint({
    required this.id,
    required this.name,
    required this.distanceFromOriginKm,
    required this.expectedTimeLabel,
    required this.progressPosition,
    this.status = CheckpointStatus.upcoming,
    this.passedAtLabel,
  });

  final String id;
  final String name;
  final int distanceFromOriginKm;
  final String expectedTimeLabel;
  final double progressPosition;
  final CheckpointStatus status;
  final String? passedAtLabel;

  RouteCheckpoint copyWith({CheckpointStatus? status, String? passedAtLabel}) {
    return RouteCheckpoint(
      id: id,
      name: name,
      distanceFromOriginKm: distanceFromOriginKm,
      expectedTimeLabel: expectedTimeLabel,
      progressPosition: progressPosition,
      status: status ?? this.status,
      passedAtLabel: passedAtLabel ?? this.passedAtLabel,
    );
  }
}

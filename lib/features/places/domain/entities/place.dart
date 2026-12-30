import '../../../../core/domain/geo_point.dart';

/// A place the traveller chose or can choose as start or destination.
final class Place {
  const Place({required this.name, this.address = '', this.point});

  /// A pin whose address is unknown (or could not be looked up).
  factory Place.pinned(GeoPoint point) => Place(
    name:
        'Pinned location (${point.latitude.toStringAsFixed(5)}, '
        '${point.longitude.toStringAsFixed(5)})',
    point: point,
  );

  final String name;

  /// Where [name] is, e.g. "Kaski, Gandaki Province, Nepal". May be empty.
  final String address;

  /// Null when only the name is known: the profile's city, or a name typed
  /// while offline. Such a place can start a trip but has no route preview.
  final GeoPoint? point;

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.name == name &&
      other.address == address &&
      other.point == point;

  @override
  int get hashCode => Object.hash(name, address, point);
}

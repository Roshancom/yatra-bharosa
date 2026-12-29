/// A saved relative or guardian who can be chosen as an Abhibhavak.
///
/// Presentation concerns such as avatar colour are derived in the UI layer
/// (see `AvatarPalette`), not stored on the entity.
class Guardian {
  const Guardian({
    required this.id,
    required this.name,
    required this.relation,
    required this.phoneNumber,
  });

  final String id;
  final String name;
  final String relation;
  final String phoneNumber;

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}

/// Which side of a family link the *other* person is on, seen from the
/// signed-in user.
enum FamilyRole {
  /// Can follow my trips when I share them with them.
  guardian,

  /// I can follow their trips when they share them with me.
  traveller,
}

/// One active family link, seen from the signed-in user.
///
/// A link alone grants no location access: a guardian sees a trip only
/// while the traveller shares that trip with them.
class FamilyMember {
  const FamilyMember({
    required this.linkId,
    required this.role,
    required this.userId,
    required this.name,
    this.relation,
    required this.since,
  });

  final String linkId;
  final FamilyRole role;
  final String userId;
  final String name;
  final String? relation;
  final DateTime since;

  String get subtitle =>
      (relation == null || relation!.trim().isEmpty) ? 'Family' : relation!;
}

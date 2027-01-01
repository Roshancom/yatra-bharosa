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
    this.contactPhone,
    this.emergencyPhone,
    this.photoPath,
    required this.since,
  });

  final String linkId;
  final FamilyRole role;
  final String userId;
  final String name;
  final String? relation;

  /// Numbers from the member's own profile, from a server with migration
  /// 20261231000100 (my guardians) and 20261231000300 (travellers I follow:
  /// only [contactPhone]).
  final String? contactPhone;
  final String? emergencyPhone;

  /// The member's photo in Storage, or null without one.
  final String? photoPath;
  final DateTime since;

  String get subtitle =>
      (relation == null || relation!.trim().isEmpty) ? 'Family' : relation!;
}

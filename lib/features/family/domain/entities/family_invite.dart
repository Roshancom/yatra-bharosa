/// An invite just created. [code] is shown once: the server keeps only a
/// hash of it.
class CreatedInvite {
  const CreatedInvite({
    required this.id,
    required this.code,
    required this.expiresAt,
  });

  final String id;
  final String code;
  final DateTime expiresAt;
}

/// An invite not yet accepted, revoked or expired.
class PendingInvite {
  const PendingInvite({
    required this.id,
    required this.label,
    this.relation,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String label;
  final String? relation;
  final DateTime createdAt;
  final DateTime expiresAt;
}

/// What happened when a code was entered.
enum InviteAcceptStatus {
  ok,

  /// Wrong, expired, used or revoked code (the server does not say which).
  invalid,

  /// The user's own invite.
  own,

  /// Already linked with this traveller.
  exists,

  /// Too many wrong codes; try again later.
  rateLimited,
}

class InviteAcceptResult {
  const InviteAcceptResult(this.status, {this.travellerName});

  final InviteAcceptStatus status;
  final String? travellerName;

  String get message => switch (status) {
    InviteAcceptStatus.ok =>
      'You are now family of ${travellerName ?? 'the traveller'}. You will '
          'see their trips when they share them with you.',
    InviteAcceptStatus.invalid =>
      'That code is not valid. It may be mistyped, expired or already used.',
    InviteAcceptStatus.own => 'This is your own invite code.',
    InviteAcceptStatus.exists =>
      'You are already family of ${travellerName ?? 'this traveller'}.',
    InviteAcceptStatus.rateLimited =>
      'Too many wrong codes. Wait an hour and try again.',
  };
}

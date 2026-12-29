import '../entities/family_invite.dart';
import '../entities/family_member.dart';

/// Family links and invites (server: `family_*` RPCs, RLS-protected).
abstract interface class FamilyRepository {
  /// Creates an invite for someone who should be able to follow my trips.
  /// Both values are required; the server rejects blank ones.
  Future<CreatedInvite> createInvite({
    required String label,
    required String relation,
  });

  Future<List<PendingInvite>> pendingInvites();

  Future<void> revokeInvite(String inviteId);

  /// Accepts a traveller's invite: I become their family member (guardian).
  Future<InviteAcceptResult> acceptInvite(String code);

  /// Everyone linked with me, both directions.
  Future<List<FamilyMember>> members();

  /// Ends a link from either side; trips shared through it stop being
  /// visible at once.
  Future<void> removeLink(String linkId);
}

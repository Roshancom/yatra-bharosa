import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/family_invite.dart';
import '../../domain/entities/family_member.dart';
import '../../domain/repositories/family_repository.dart';

/// [FamilyRepository] over the `family_*` RPCs. The server checks the caller
/// on every call (auth.uid()); RLS limits reads to the caller's own rows.
class SupabaseFamilyRepository implements FamilyRepository {
  SupabaseFamilyRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<CreatedInvite> createInvite({
    required String label,
    required String relation,
  }) => ErrorMapper.guard(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'create_family_invite',
      params: {'p_label': label.trim(), 'p_relation': relation.trim()},
    );
    final row = rows.single as Map<String, dynamic>;
    return CreatedInvite(
      id: row['id'] as String,
      code: row['code'] as String,
      expiresAt: DateTime.parse(row['expires_at'] as String).toUtc(),
    );
  });

  @override
  Future<List<PendingInvite>> pendingInvites() => ErrorMapper.guard(() async {
    final rows = await _client
        .from('family_invites')
        .select('id, invitee_label, relation, created_at, expires_at')
        .isFilter('accepted_at', null)
        .isFilter('revoked_at', null)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false);
    return [
      for (final row in rows)
        PendingInvite(
          id: row['id'] as String,
          label: row['invitee_label'] as String,
          relation: row['relation'] as String?,
          createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
          expiresAt: DateTime.parse(row['expires_at'] as String).toUtc(),
        ),
    ];
  });

  @override
  Future<void> revokeInvite(String inviteId) => ErrorMapper.guard(
    () => _client.rpc<void>(
      'revoke_family_invite',
      params: {'p_invite': inviteId},
    ),
  );

  @override
  Future<InviteAcceptResult> acceptInvite(String code) =>
      ErrorMapper.guard(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'accept_family_invite',
          params: {'p_code': code},
        );
        final row = rows.single as Map<String, dynamic>;
        final status = switch (row['status']) {
          'ok' => InviteAcceptStatus.ok,
          'own' => InviteAcceptStatus.own,
          'exists' => InviteAcceptStatus.exists,
          'rate_limited' => InviteAcceptStatus.rateLimited,
          _ => InviteAcceptStatus.invalid,
        };
        return InviteAcceptResult(
          status,
          travellerName: row['traveller_name'] as String?,
        );
      });

  @override
  Future<List<FamilyMember>> members() => ErrorMapper.guard(() async {
    final rows = await _client.rpc<List<dynamic>>('list_family');
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        FamilyMember(
          linkId: r['link_id'] as String,
          role: r['role'] == 'guardian'
              ? FamilyRole.guardian
              : FamilyRole.traveller,
          userId: r['other_id'] as String,
          name: (r['other_name'] ?? r['label'] ?? 'Family member') as String,
          relation: r['relation'] as String?,
          contactPhone: r['contact_phone'] as String?,
          emergencyPhone: r['emergency_phone'] as String?,
          photoPath: r['photo_path'] as String?,
          since: DateTime.parse(r['created_at'] as String).toUtc(),
        ),
    ];
  });

  @override
  Future<void> removeLink(String linkId) => ErrorMapper.guard(
    () => _client.rpc<void>('remove_family_link', params: {'p_link': linkId}),
  );
}

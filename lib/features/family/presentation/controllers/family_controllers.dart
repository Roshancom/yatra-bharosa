import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/session_controller.dart';
import '../../domain/entities/family_invite.dart';
import '../../domain/entities/family_member.dart';
import '../../family_di.dart';

/// Everyone linked with the signed-in user (both directions).
final familyMembersProvider = FutureProvider.autoDispose<List<FamilyMember>>((
  ref,
) {
  // Re-load for another account.
  ref.watch(authUserProvider.select((user) => user?.id));
  return ref.watch(familyRepositoryProvider).members();
});

/// People who can follow my trips when I share them.
final myGuardiansProvider = FutureProvider.autoDispose<List<FamilyMember>>(
  (ref) async => [
    for (final m in await ref.watch(familyMembersProvider.future))
      if (m.role == FamilyRole.guardian) m,
  ],
);

final pendingInvitesProvider = FutureProvider.autoDispose<List<PendingInvite>>((
  ref,
) {
  ref.watch(authUserProvider.select((user) => user?.id));
  return ref.watch(familyRepositoryProvider).pendingInvites();
});

/// Guardians (user ids) picked on Start Travel for the next trip. Nobody is
/// picked by default: sharing is always an explicit choice.
class SelectedGuardiansNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(authUserProvider.select((user) => user?.id));
    return const {};
  }

  void toggle(String userId) => state = state.contains(userId)
      ? ({...state}..remove(userId))
      : {...state, userId};

  /// Drops picks that are no longer family.
  void retainOnly(Iterable<String> userIds) {
    final allowed = userIds.toSet();
    if (state.any((id) => !allowed.contains(id))) {
      state = state.intersection(allowed);
    }
  }

  void clear() => state = const {};
}

final selectedGuardiansProvider =
    NotifierProvider<SelectedGuardiansNotifier, Set<String>>(
      SelectedGuardiansNotifier.new,
    );

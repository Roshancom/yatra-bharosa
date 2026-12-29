import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/guardian.dart';
import '../../guardians_di.dart';

/// List of saved relatives / guardians.
class GuardiansNotifier extends Notifier<List<Guardian>> {
  @override
  List<Guardian> build() {
    return ref.read(guardianRepositoryProvider).getSavedGuardians();
  }

  void addGuardian({
    required String name,
    required String phoneNumber,
    String relation = 'Family',
  }) {
    final trimmedName = name.trim();
    final trimmedPhone = phoneNumber.trim();
    if (trimmedName.isEmpty || trimmedPhone.isEmpty) return;
    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final next = Guardian(
      id: id,
      name: trimmedName,
      relation: relation.trim().isEmpty ? 'Family' : relation.trim(),
      phoneNumber: trimmedPhone,
    );
    state = [...state, next];
    ref.read(selectedGuardianIdsProvider.notifier).select(id);
  }
}

final guardiansProvider = NotifierProvider<GuardiansNotifier, List<Guardian>>(
  GuardiansNotifier.new,
);

/// Selected guardian IDs for the next/current Yatri trip (Sunita & Rajan by default).
class SelectedGuardianIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {'sunita', 'rajan'};

  void toggle(String id) {
    if (state.contains(id)) {
      state = {...state}..remove(id);
    } else {
      state = {...state, id};
    }
  }

  void select(String id) {
    state = {...state, id};
  }
}

final selectedGuardianIdsProvider =
    NotifierProvider<SelectedGuardianIdsNotifier, Set<String>>(
      SelectedGuardianIdsNotifier.new,
    );

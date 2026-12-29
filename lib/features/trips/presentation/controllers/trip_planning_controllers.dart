import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/session_controller.dart';

/// Selected origin on Start Travel (defaults to the profile's city; empty
/// until the traveller picks one otherwise).
class SelectedOriginNotifier extends Notifier<String> {
  @override
  String build() {
    final profile = ref.watch(userProfileProvider);
    return (profile != null && profile.city.trim().isNotEmpty)
        ? profile.city.trim()
        : '';
  }

  void setOrigin(String city) {
    state = city;
  }
}

final selectedOriginProvider = NotifierProvider<SelectedOriginNotifier, String>(
  SelectedOriginNotifier.new,
);

/// Selected destination on Start Travel; the traveller always chooses it.
class SelectedDestinationNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setDestination(String city) {
    state = city;
  }
}

final selectedDestinationProvider =
    NotifierProvider<SelectedDestinationNotifier, String>(
      SelectedDestinationNotifier.new,
    );

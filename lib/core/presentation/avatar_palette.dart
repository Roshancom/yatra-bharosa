import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Avatar colours for people lists, assigned by position in the list.
///
/// Colour is a presentation concern, so domain entities no longer carry it.
/// Position-based assignment reproduces the v1 design exactly
/// (1st teal, 2nd navy, 3rd muted, then repeat).
abstract final class AvatarPalette {
  static const List<Color> colors = [
    AppColors.teal,
    AppColors.navy,
    AppColors.avatarMuted,
  ];

  static Color at(int index) => colors[(index < 0 ? 0 : index) % colors.length];
}

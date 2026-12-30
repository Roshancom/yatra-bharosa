import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// A map pin whose tip is exactly at the bottom centre of its box.
class MapPin extends StatelessWidget {
  const MapPin({super.key, this.color = AppColors.teal, this.size = 44});

  final Color color;
  final double size;

  /// The icon's tip is 22/24 of the way down; the rest is empty.
  static double heightFor(double size) => size * 22 / 24;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: heightFor(size),
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxHeight: size,
      child: Icon(
        Icons.location_on,
        size: size,
        color: color,
        shadows: const [Shadow(color: AppColors.white, blurRadius: 6)],
      ),
    ),
  );
}

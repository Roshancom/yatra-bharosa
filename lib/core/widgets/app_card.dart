import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Mode-aware card container: tinted in Yatri mode, white with soft shadow in Abhibhavak mode.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.mode = AppMode.yatri,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.border,
    this.boxShadow,
    this.onTap,
  });

  final Widget child;
  final AppMode mode;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isAbhibhavak = mode == AppMode.abhibhavak;
    final resolvedBg = backgroundColor ??
        (isAbhibhavak ? AppColors.white : AppColors.cardTint);
    final resolvedShadow = boxShadow ??
        (isAbhibhavak ? AppColors.abhibhavakCardShadow : null);

    final decoration = BoxDecoration(
      color: resolvedBg,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      border: border,
      boxShadow: resolvedShadow,
    );

    if (onTap == null) {
      return Container(
        padding: padding,
        decoration: decoration,
        child: child,
      );
    }

    return Container(
      decoration: decoration,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Reusable row tile showing a person's initial avatar, name, subtitle, and trailing widget/action.
class PersonTile extends StatelessWidget {
  const PersonTile({
    super.key,
    required this.name,
    required this.subtitle,
    required this.avatarColor,
    this.isSelected = false,
    this.trailingText,
    this.trailing,
    this.onTap,
    this.boxShadow,
    this.photo,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  });

  final String name;
  final String subtitle;
  final Color avatarColor;
  final bool isSelected;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;
  final List<BoxShadow>? boxShadow;

  /// Shown instead of the initial when there is one.
  final Uint8List? photo;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final bgColor = isSelected ? AppColors.tealLight : AppColors.white;
    final borderColor = isSelected ? AppColors.teal : AppColors.border;
    final borderWidth = isSelected ? 1.5 : 1.0;

    return Container(
      constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: boxShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          child: Padding(
            padding: padding,
            child: Row(
              children: [
                PersonAvatar(
                  initial: initial,
                  color: avatarColor,
                  photo: photo,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (trailingText != null)
                  Text(
                    trailingText!,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppColors.tealDarkText
                          : AppColors.mutedText,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular initial avatar used across guardian tiles, cards, and headers.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    required this.initial,
    required this.color,
    this.size = 42,
    this.fontSize = 16,
    this.borderColor,
    this.borderWidth = 0,
    this.photo,
  });

  final String initial;
  final Color color;
  final double size;
  final double fontSize;
  final Color? borderColor;
  final double borderWidth;

  /// Shown instead of the initial when there is one.
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    final letter = Text(
      initial,
      style: GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        color: AppColors.white,
      ),
    );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: borderColor != null && borderWidth > 0
            ? Border.all(color: borderColor!, width: borderWidth)
            : null,
      ),
      child: photo == null
          ? letter
          : ClipOval(
              child: Image.memory(
                photo!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => letter,
              ),
            ),
    );
  }
}

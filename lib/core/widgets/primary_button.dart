import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

enum PrimaryButtonVariant {
  filledNavy,
  filledTeal,
  outlinedNavy,
}

/// Standard full-width action button (min height 52, radius 14).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PrimaryButtonVariant.filledNavy,
  });

  final String label;
  final VoidCallback? onPressed;
  final PrimaryButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null;
    final isOutlined = variant == PrimaryButtonVariant.outlinedNavy;
    final activeBg = variant == PrimaryButtonVariant.filledTeal
        ? AppColors.teal
        : AppColors.navy;

    final bgColor = isOutlined
        ? AppColors.white
        : (isDisabled ? AppColors.inputBorder : activeBg);

    final fgColor = isOutlined
        ? (isDisabled ? AppColors.mutedText : AppColors.navy)
        : AppColors.white;

    return SizedBox(
      width: double.infinity,
      height: AppTheme.buttonMinHeight,
      child: isOutlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                backgroundColor: bgColor,
                foregroundColor: fgColor,
                side: BorderSide(
                  color: isDisabled ? AppColors.inputBorder : AppColors.navy,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
                ),
                textStyle: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(label),
            )
          : ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: bgColor,
                foregroundColor: fgColor,
                disabledBackgroundColor: AppColors.inputBorder,
                disabledForegroundColor: AppColors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
                ),
                textStyle: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(label),
            ),
    );
  }
}

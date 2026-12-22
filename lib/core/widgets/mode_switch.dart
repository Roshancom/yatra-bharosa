import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models.dart';
import '../theme/app_colors.dart';

/// Top segmented control switching between Yatri and Abhibhavak modes.
class ModeSwitch extends StatelessWidget {
  const ModeSwitch({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final AppMode mode;
  final ValueChanged<AppMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.segmentedBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SegmentButton(
            label: 'Yatri',
            isSelected: mode == AppMode.yatri,
            activeColor: AppColors.teal,
            onTap: () => onChanged(AppMode.yatri),
          ),
          _SegmentButton(
            label: 'Abhibhavak',
            isSelected: mode == AppMode.abhibhavak,
            activeColor: AppColors.navy,
            onTap: () => onChanged(AppMode.abhibhavak),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected ? AppColors.white : AppColors.mutedText,
            ),
          ),
        ),
      ),
    );
  }
}

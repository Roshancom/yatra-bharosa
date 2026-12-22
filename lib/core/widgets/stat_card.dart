import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';

/// Compact metric card displaying an uppercase label and a bold navy value.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.mode = AppMode.yatri,
  });

  final String label;
  final String value;
  final AppMode mode;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      mode: mode,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTheme.labelUppercase,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTheme.bigNumber,
          ),
        ],
      ),
    );
  }
}

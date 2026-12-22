import 'package:material_ui/material_ui.dart';

/// Design tokens for Yatra Bharosa.
abstract final class AppColors {
  static const Color navy = Color(0xFF14305C);
  static const Color teal = Color(0xFF1E7A68);
  static const Color tealLight = Color(0xFFE8F4F1);
  static const Color tealDarkText = Color(0xFF17695A);

  static const Color red = Color(0xFFB02A2A);
  static const Color redBg = Color(0xFFFDECEC);

  static const Color warning = Color(0xFF9A5B00);
  static const Color warningBg = Color(0xFFFFF4E0);

  static const Color text = Color(0xFF0F1B2D);
  static const Color mutedText = Color(0xFF55657A);
  static const Color avatarMuted = Color(0xFF8FA0B5);

  static const Color white = Color(0xFFFFFFFF);
  static const Color cardTint = Color(0xFFEEF3F8);
  static const Color border = Color(0xFFDCE4EE);
  static const Color inputBorder = Color(0xFFC5D0DE);
  static const Color segmentedBg = Color(0xFFE3EAF3);
  static const Color abhibhavakBg = Color(0xFFF4F7FB);
  static const Color progressTrack = Color(0xFFDCE4EE);

  static const List<BoxShadow> abhibhavakCardShadow = [
    BoxShadow(
      color: Color(0x1F14305C), // rgba(20, 48, 92, 0.12)
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ];
}

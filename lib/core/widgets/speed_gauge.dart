import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Half-circle speedometer gauge (0 to 120 km/h) with 14px round-capped arcs.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.speedKmh,
    this.maxSpeedKmh = 120,
  });

  final int speedKmh;
  final int maxSpeedKmh;

  @override
  Widget build(BuildContext context) {
    final progress = maxSpeedKmh <= 0
        ? 0.0
        : (speedKmh / maxSpeedKmh).clamp(0.0, 1.0);

    return SizedBox(
      width: 196,
      height: 118,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: CustomPaint(
                painter: _SpeedGaugePainter(progress: progress),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$speedKmh',
                  style: GoogleFonts.inter(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'km/h',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedGaugePainter extends CustomPainter {
  const _SpeedGaugePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 14.0;
    final radius = math.min(size.width / 2, size.height) - strokeWidth / 2;
    final center = Offset(size.width / 2, size.height - strokeWidth / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = AppColors.progressTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final valuePaint = Paint()
      ..color = AppColors.teal
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Slightly deeper than 180° at ends matches the screenshot's soft arch.
    const startAngle = math.pi * 0.94;
    const totalSweep = math.pi * 1.12;

    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        startAngle,
        totalSweep * progress,
        false,
        valuePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedGaugePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

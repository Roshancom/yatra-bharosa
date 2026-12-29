import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/route_checkpoint.dart';
import '../../domain/entities/trip_enums.dart';

// TODO(map): Replace this placeholder CustomPainter with flutter_map or
// google_maps_flutter using live coordinates from Geolocator / Firebase.

/// Custom-painted route map showing travelled path, highway checkpoints, and live Yatri pin.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.progress,
    this.height = 172,
    this.checkpoints = const [],
    this.isOffline = false,
    this.isSosActive = false,
  });

  final double progress;
  final double height;
  final List<RouteCheckpoint> checkpoints;
  final bool isOffline;
  final bool isSosActive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _RouteMapPainter(
          progress: progress.clamp(0.0, 1.0),
          checkpoints: checkpoints,
          isOffline: isOffline,
          isSosActive: isSosActive,
        ),
      ),
    );
  }
}

class _RouteMapPainter extends CustomPainter {
  const _RouteMapPainter({
    required this.progress,
    required this.checkpoints,
    required this.isOffline,
    required this.isSosActive,
  });

  final double progress;
  final List<RouteCheckpoint> checkpoints;
  final bool isOffline;
  final bool isSosActive;

  @override
  void paint(Canvas canvas, Size size) {
    final start = Offset(size.width * 0.09, size.height * 0.76);
    final end = Offset(size.width * 0.91, size.height * 0.24);

    final control1 = Offset(size.width * 0.34, size.height * 0.72);
    final control2 = Offset(size.width * 0.36, size.height * 0.42);
    final mid = Offset(size.width * 0.50, size.height * 0.46);
    final control3 = Offset(size.width * 0.65, size.height * 0.50);
    final control4 = Offset(size.width * 0.78, size.height * 0.32);

    final fullPath = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        control1.dx,
        control1.dy,
        control2.dx,
        control2.dy,
        mid.dx,
        mid.dy,
      )
      ..cubicTo(
        control3.dx,
        control3.dy,
        control4.dx,
        control4.dy,
        end.dx,
        end.dy,
      );

    // Subtle background grid lines for map depth.
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final greyPaint = Paint()
      ..color = AppColors.inputBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;

    final activeStrokeColor = isSosActive
        ? AppColors.red
        : (isOffline ? AppColors.warning : AppColors.teal);

    final activePaint = Paint()
      ..color = activeStrokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(fullPath, greyPaint);

    Offset pinPosition = start;
    final metrics = fullPath.computeMetrics().toList();
    if (metrics.isNotEmpty) {
      final metric = metrics.first;
      final travelledLength = metric.length * progress;
      final travelledPath = metric.extractPath(0, travelledLength);
      canvas.drawPath(travelledPath, activePaint);
      final tangent = metric.getTangentForOffset(travelledLength);
      if (tangent != null) {
        pinPosition = tangent.position;
      }

      // Draw intermediate & endpoint checkpoints along the route curve.
      for (var i = 0; i < checkpoints.length; i++) {
        final cp = checkpoints[i];
        final cpOffset = metric.getTangentForOffset(
          metric.length * cp.progressPosition,
        );
        if (cpOffset == null) continue;
        final pos = cpOffset.position;

        final isPassed = cp.status == CheckpointStatus.passed;
        final isDelayed = cp.status == CheckpointStatus.delayed;
        final dotColor = isDelayed
            ? AppColors.warning
            : (isPassed ? AppColors.teal : AppColors.white);
        final borderColor = isDelayed
            ? AppColors.warning
            : (isPassed ? AppColors.teal : AppColors.navy);

        canvas.drawCircle(
          pos,
          5.5,
          Paint()
            ..color = dotColor
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          pos,
          5.5,
          Paint()
            ..color = borderColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );

        final textPainter = TextPainter(
          text: TextSpan(
            text: cp.name,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isPassed ? FontWeight.w600 : FontWeight.w500,
              color: AppColors.navy,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final labelAbove = i.isOdd;
        final dx = (pos.dx - textPainter.width / 2).clamp(
          4.0,
          size.width - textPainter.width - 4.0,
        );
        final dy = labelAbove
            ? (pos.dy - 20).clamp(2.0, size.height - 14.0)
            : (pos.dy + 10).clamp(2.0, size.height - 14.0);
        textPainter.paint(canvas, Offset(dx, dy));
      }
    }

    if (checkpoints.isEmpty) {
      final endpointPaint = Paint()
        ..color = AppColors.navy
        ..style = PaintingStyle.fill;
      canvas.drawCircle(start, 5.5, endpointPaint);
      canvas.drawCircle(end, 5.5, endpointPaint);
    }

    // Yatri current location pin: outer SOS/halo + active fill.
    if (isSosActive) {
      canvas.drawCircle(
        pinPosition,
        16.0,
        Paint()
          ..color = AppColors.red.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill,
      );
    }
    canvas.drawCircle(
      pinPosition,
      11.5,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      pinPosition,
      8.5,
      Paint()
        ..color = activeStrokeColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _RouteMapPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.checkpoints != checkpoints ||
        oldDelegate.isOffline != isOffline ||
        oldDelegate.isSosActive != isSosActive;
  }
}

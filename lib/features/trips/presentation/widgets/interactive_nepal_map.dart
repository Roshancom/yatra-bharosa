import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/domain/app_mode.dart';
import '../../../places/domain/entities/nepal_destination.dart';

enum MapSelectionTarget { origin, destination }

/// Interactive mini map of Nepal allowing the Yatri to inspect main hubs
/// and tap pins to set both Origin (From) and Destination.
class InteractiveNepalMap extends StatelessWidget {
  const InteractiveNepalMap({
    super.key,
    required this.places,
    required this.origin,
    required this.destination,
    required this.activeTarget,
    required this.onTargetChanged,
    required this.onPlaceSelected,
  });

  final List<NepalDestination> places;
  final String origin;
  final String destination;
  final MapSelectionTarget activeTarget;
  final ValueChanged<MapSelectionTarget> onTargetChanged;
  final ValueChanged<String> onPlaceSelected;

  static const double _minLat = 26.15;
  static const double _maxLat = 28.65;
  static const double _minLng = 81.10;
  static const double _maxLng = 87.85;

  Offset _project(double lat, double lng, Size size) {
    const padX = 24.0;
    const padY = 20.0;
    final usableW = (size.width - padX * 2).clamp(1.0, double.infinity);
    final usableH = (size.height - padY * 2).clamp(1.0, double.infinity);

    final nx = ((lng - _minLng) / (_maxLng - _minLng)).clamp(0.0, 1.0);
    final ny = 1.0 - ((lat - _minLat) / (_maxLat - _minLat)).clamp(0.0, 1.0);

    return Offset(padX + nx * usableW, padY + ny * usableH);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      mode: AppMode.yatri,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _TargetPill(
                label: 'Set From',
                dotColor: AppColors.navy,
                selected: activeTarget == MapSelectionTarget.origin,
                onTap: () => onTargetChanged(MapSelectionTarget.origin),
              ),
              _TargetPill(
                label: 'Set Destination',
                dotColor: AppColors.teal,
                selected: activeTarget == MapSelectionTarget.destination,
                onTap: () => onTargetChanged(MapSelectionTarget.destination),
              ),
              Text(
                'Tap pin',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.mutedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 184,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  final originPlace = _findPlace(origin);
                  final destPlace = _findPlace(destination);

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _NepalMapPainter(
                            originOffset: originPlace != null
                                ? _project(
                                    originPlace.latitude,
                                    originPlace.longitude,
                                    size,
                                  )
                                : null,
                            destOffset: destPlace != null
                                ? _project(
                                    destPlace.latitude,
                                    destPlace.longitude,
                                    size,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      for (final place in places)
                        ..._buildCityPinWidgets(
                          place: place,
                          pos: _project(place.latitude, place.longitude, size),
                          isOrigin:
                              place.city.toLowerCase() ==
                              origin.trim().toLowerCase(),
                          isDestination:
                              place.city.toLowerCase() ==
                              destination.trim().toLowerCase(),
                          size: size,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  NepalDestination? _findPlace(String name) {
    final clean = name.trim().toLowerCase();
    for (final p in places) {
      if (p.city.toLowerCase() == clean) return p;
    }
    return null;
  }

  List<Widget> _buildCityPinWidgets({
    required NepalDestination place,
    required Offset pos,
    required bool isOrigin,
    required bool isDestination,
    required Size size,
  }) {
    final isSelected = isOrigin || isDestination;
    final pinColor = isDestination
        ? AppColors.teal
        : (isOrigin ? AppColors.navy : AppColors.avatarMuted);
    final pinSize = isSelected ? 14.0 : 9.0;

    final putLabelAbove =
        place.city == 'Pokhara' ||
        place.city == 'Kathmandu' ||
        place.city == 'Dharan' ||
        place.city == 'Butwal' ||
        place.city == 'Nepalgunj';

    final left = (pos.dx - 38).clamp(2.0, size.width - 78);
    final top = putLabelAbove
        ? (pos.dy - 22).clamp(2.0, size.height - 24)
        : (pos.dy + 8).clamp(2.0, size.height - 18);

    return [
      Positioned(
        left: left,
        top: top,
        width: 76,
        child: IgnorePointer(
          child: Text(
            place.city,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: isSelected ? 10.5 : 9.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? pinColor : AppColors.mutedText,
            ),
          ),
        ),
      ),
      Positioned(
        left: pos.dx - 10,
        top: pos.dy - 10,
        width: 20,
        height: 20,
        child: GestureDetector(
          key: ValueKey('map-pin-${place.city}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onPlaceSelected(place.city),
          child: Center(
            child: Container(
              width: pinSize,
              height: pinSize,
              decoration: BoxDecoration(
                color: pinColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.white,
                  width: isSelected ? 2.5 : 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: pinColor.withValues(alpha: 0.35),
                          blurRadius: 6,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _TargetPill extends StatelessWidget {
  const _TargetPill({
    required this.label,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.chipRadius),
          border: Border.all(
            color: selected ? dotColor : AppColors.inputBorder,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.text : AppColors.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NepalMapPainter extends CustomPainter {
  const _NepalMapPainter({this.originOffset, this.destOffset});

  final Offset? originOffset;
  final Offset? destOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (var i = 1; i < 6; i++) {
      final x = size.width * (i / 6);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    final outline = Path()
      ..moveTo(size.width * 0.05, size.height * 0.25)
      ..lineTo(size.width * 0.24, size.height * 0.14)
      ..lineTo(size.width * 0.50, size.height * 0.24)
      ..lineTo(size.width * 0.72, size.height * 0.30)
      ..lineTo(size.width * 0.94, size.height * 0.42)
      ..lineTo(size.width * 0.93, size.height * 0.84)
      ..lineTo(size.width * 0.68, size.height * 0.82)
      ..lineTo(size.width * 0.42, size.height * 0.68)
      ..lineTo(size.width * 0.14, size.height * 0.56)
      ..close();

    canvas.drawPath(
      outline,
      Paint()
        ..color = AppColors.abhibhavakBg
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      outline,
      Paint()
        ..color = AppColors.inputBorder.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (originOffset != null && destOffset != null) {
      final midX = (originOffset!.dx + destOffset!.dx) / 2;
      final midY = ((originOffset!.dy + destOffset!.dy) / 2) - 18;
      final routePath = Path()
        ..moveTo(originOffset!.dx, originOffset!.dy)
        ..quadraticBezierTo(midX, midY, destOffset!.dx, destOffset!.dy);

      canvas.drawPath(
        routePath,
        Paint()
          ..color = AppColors.teal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NepalMapPainter oldDelegate) {
    return oldDelegate.originOffset != originOffset ||
        oldDelegate.destOffset != destOffset;
  }
}

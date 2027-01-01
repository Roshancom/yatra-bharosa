import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/primary_button.dart';
import '../domain/photo_processor.dart';

/// Lets the user move and zoom [bytes] inside a square. Pops the chosen
/// [PhotoCrop], or null when cancelled.
class PhotoCropScreen extends StatefulWidget {
  const PhotoCropScreen({
    super.key,
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;

  /// Size of the picture in pixels, upright.
  final int width;
  final int height;

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  final _view = TransformationController();
  double? _viewport;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  /// Screen points per picture pixel before zooming: the picture just covers
  /// the square.
  double _scale(double viewport) =>
      viewport / math.min(widget.width, widget.height);

  void _centre(double viewport) {
    if (_viewport == viewport) return;
    _viewport = viewport;
    final scale = _scale(viewport);
    _view.value = Matrix4.translationValues(
      (viewport - widget.width * scale) / 2,
      (viewport - widget.height * scale) / 2,
      0,
    );
  }

  void _use() {
    final scale = _scale(_viewport!);
    final corner = _view.toScene(Offset.zero);
    Navigator.of(context).pop(
      PhotoCrop(
        x: (corner.dx / scale).round(),
        y: (corner.dy / scale).round(),
        side: (_viewport! / _view.value.getMaxScaleOnAxis() / scale).round(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.white,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.screenHorizontalPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Position your photo', style: AppTheme.h1),
            const SizedBox(height: 6),
            Text('Drag to move, pinch to zoom.', style: AppTheme.body),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final viewport = constraints.maxWidth;
                      _centre(viewport);
                      final scale = _scale(viewport);
                      return Stack(
                        children: [
                          InteractiveViewer(
                            transformationController: _view,
                            constrained: false,
                            minScale: 1,
                            maxScale: 5,
                            child: Image.memory(
                              widget.bytes,
                              width: widget.width * scale,
                              height: widget.height * scale,
                              fit: BoxFit.fill,
                            ),
                          ),
                          // How it will look as an avatar.
                          IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.white,
                                  width: 2,
                                ),
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            PrimaryButton(
              label: 'Use photo',
              variant: PrimaryButtonVariant.filledTeal,
              onPressed: _use,
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Cancel',
              variant: PrimaryButtonVariant.outlinedNavy,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

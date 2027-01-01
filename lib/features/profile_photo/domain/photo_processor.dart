import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// The square the user chose, in pixels of the upright picture.
class PhotoCrop {
  const PhotoCrop({required this.x, required this.y, required this.side});

  final int x;
  final int y;
  final int side;
}

/// JPEG files made from one chosen picture.
class ProcessedPhoto {
  const ProcessedPhoto({required this.full, required this.thumbnail});

  final Uint8List full;
  final Uint8List thumbnail;
}

/// Prepares a picture for upload: upright, cropped, at most [maxSide] pixels
/// (never enlarged), JPEG, with a thumbnail. Slow: run it off the UI thread.
abstract final class PhotoProcessor {
  static const maxSide = 1024;
  static const thumbnailSide = 256;
  static const quality = 85;

  /// Throws [FormatException] when [bytes] is not a readable picture.
  static ProcessedPhoto process(Uint8List bytes, PhotoCrop crop) {
    final decoded = img.decodeImage(bytes, frame: 0);
    if (decoded == null) throw const FormatException('Unreadable picture');
    final upright = img.bakeOrientation(decoded);

    final shortest = math.min(upright.width, upright.height);
    final side = math.max(1, math.min(crop.side, shortest));
    final square = img.copyCrop(
      upright,
      x: math.max(0, math.min(crop.x, upright.width - side)),
      y: math.max(0, math.min(crop.y, upright.height - side)),
      width: side,
      height: side,
    );
    // Drawn on a new picture: no EXIF, location or other metadata comes
    // along, and transparent areas become white.
    final clean = img.Image(width: side, height: side)
      ..clear(img.ColorRgb8(255, 255, 255));
    img.compositeImage(clean, square);

    return ProcessedPhoto(
      full: _encode(clean, maxSide),
      thumbnail: _encode(clean, thumbnailSide),
    );
  }

  static Uint8List _encode(img.Image square, int side) => img.encodeJpg(
    square.width <= side
        ? square
        : img.copyResize(
            square,
            width: side,
            height: side,
            interpolation: img.Interpolation.average,
          ),
    quality: quality,
  );
}

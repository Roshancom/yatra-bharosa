import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:yatra_bharosa/features/profile_photo/domain/photo_processor.dart';

/// A JPEG whose top half is red and bottom half blue, optionally tagged as
/// turned and with a location (test values).
Uint8List _jpeg(int width, int height, {int? orientation}) {
  final picture = img.Image(width: width, height: height)
    ..clear(img.ColorRgb8(0, 0, 255));
  img.fillRect(
    picture,
    x1: 0,
    y1: 0,
    x2: width - 1,
    y2: height ~/ 2 - 1,
    color: img.ColorRgb8(255, 0, 0),
  );
  if (orientation != null) {
    picture.exif.imageIfd.orientation = orientation;
    picture.exif.imageIfd.make = 'TestPhone';
    picture.exif.gpsIfd.gpsLatitude = 27.7;
  }
  return img.encodeJpg(picture);
}

void main() {
  test('a large photo is resized to 1024 and gets a 256 thumbnail', () {
    final source = _jpeg(2000, 1500);
    final photo = PhotoProcessor.process(
      source,
      const PhotoCrop(x: 250, y: 0, side: 1500),
    );
    final full = img.decodeJpg(photo.full)!;
    final thumbnail = img.decodeJpg(photo.thumbnail)!;
    expect((full.width, full.height), (1024, 1024));
    expect((thumbnail.width, thumbnail.height), (256, 256));
    expect(photo.thumbnail.length, lessThan(photo.full.length));
  });

  test('a small photo is not enlarged; a crop outside it is corrected', () {
    final photo = PhotoProcessor.process(
      _jpeg(300, 200),
      const PhotoCrop(x: 250, y: -5, side: 900),
    );
    expect(img.decodeJpg(photo.full)!.width, 200);
    expect(img.decodeJpg(photo.thumbnail)!.width, 200);
  });

  test('a turned photo is made upright and carries no EXIF or location', () {
    // Orientation 6: shown turned 90 degrees clockwise, so the stored top
    // (red) is on the right.
    final source = _jpeg(400, 200, orientation: 6);
    expect(latin1.decode(source), contains('TestPhone'));
    final photo = PhotoProcessor.process(
      source,
      const PhotoCrop(x: 0, y: 100, side: 200),
    );
    final full = img.decodeJpg(photo.full)!;
    expect(full.width, 200);
    expect(full.getPixel(180, 100).r, greaterThan(200));
    expect(full.getPixel(20, 100).b, greaterThan(200));
    for (final jpeg in [photo.full, photo.thumbnail]) {
      expect(latin1.decode(jpeg), isNot(contains('Exif')));
      expect(latin1.decode(jpeg), isNot(contains('TestPhone')));
    }
  });

  test('a file that is not a picture is refused', () {
    expect(
      () => PhotoProcessor.process(
        Uint8List.fromList(utf8.encode('not a picture')),
        const PhotoCrop(x: 0, y: 0, side: 10),
      ),
      throwsA(isA<Exception>()),
    );
  });
}

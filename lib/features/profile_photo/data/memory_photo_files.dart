import 'dart:typed_data';

import '../domain/profile_photo_contracts.dart';

/// [PhotoFiles] for browsers, which have no app folder: files last until the
/// page is closed.
class MemoryPhotoFiles implements PhotoFiles {
  final waiting = <String, Uint8List>{};
  final cached = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String path) async => waiting[path] ?? cached[path];

  @override
  Future<void> saveWaiting(String path, Uint8List jpeg) async =>
      waiting[path] = jpeg;

  @override
  Future<void> markUploaded(String path) async {
    final jpeg = waiting.remove(path);
    if (jpeg != null) cached[path] = jpeg;
  }

  @override
  Future<void> cache(String path, Uint8List jpeg) async => cached[path] = jpeg;

  @override
  Future<void> delete(String path) async {
    waiting.remove(path);
    cached.remove(path);
  }

  @override
  Future<void> clearCache() async => cached.clear();
}

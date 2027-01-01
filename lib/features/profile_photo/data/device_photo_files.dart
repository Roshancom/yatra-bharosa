import 'dart:io';
import 'dart:typed_data';

import '../../../core/error/app_failure.dart';
import '../domain/profile_photo_contracts.dart';

/// [PhotoFiles] in the app's private folder.
class DevicePhotoFiles implements PhotoFiles {
  DevicePhotoFiles(this._appFolder);

  final Future<Directory> Function() _appFolder;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FileSystemException catch (error, stack) {
      Error.throwWithStackTrace(
        LocalStorageFailure('Photo file error', error),
        stack,
      );
    }
  }

  Future<Directory> _folder(String name) async =>
      Directory('${(await _appFolder()).path}/profile_photos/$name')
          .create(recursive: true);

  static String _name(String path) => path.replaceAll('/', '_');

  Future<File> _waiting(String path) async =>
      File('${(await _folder('waiting')).path}/${_name(path)}');

  Future<File> _cached(String path) async =>
      File('${(await _folder('cache')).path}/${_name(path)}');

  /// Written under another name first, so a half-written file is never read.
  static Future<void> _write(File file, Uint8List bytes) async {
    final partial = File('${file.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(file.path);
  }

  @override
  Future<Uint8List?> read(String path) => _guard(() async {
    for (final file in [await _waiting(path), await _cached(path)]) {
      if (await file.exists()) return file.readAsBytes();
    }
    return null;
  });

  @override
  Future<void> saveWaiting(String path, Uint8List jpeg) =>
      _guard(() async => _write(await _waiting(path), jpeg));

  @override
  Future<void> markUploaded(String path) => _guard(() async {
    final file = await _waiting(path);
    if (await file.exists()) await file.rename((await _cached(path)).path);
  });

  @override
  Future<void> cache(String path, Uint8List jpeg) => _guard(() async {
    final file = await _cached(path);
    await _write(file, jpeg);
    final owner = '${path.split('/').first}_';
    final isThumbnail = path.endsWith('_thumb.jpg');
    await for (final other in file.parent.list()) {
      final name = other.uri.pathSegments.last;
      if (name != _name(path) &&
          name.startsWith(owner) &&
          name.endsWith('_thumb.jpg') == isThumbnail) {
        await other.delete();
      }
    }
  });

  @override
  Future<void> delete(String path) => _guard(() async {
    for (final file in [await _waiting(path), await _cached(path)]) {
      if (await file.exists()) await file.delete();
    }
  });

  @override
  Future<void> clearCache() =>
      _guard(() async => (await _folder('cache')).delete(recursive: true));
}

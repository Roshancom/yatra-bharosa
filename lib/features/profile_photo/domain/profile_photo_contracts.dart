import 'dart:typed_data';

/// Names of a user's photo files. The full-size path is what
/// `profiles.photo_path` holds; the thumbnail's name follows from it.
abstract final class PhotoPath {
  static String create(String userId, String photoId) => '$userId/$photoId.jpg';

  static String thumbnailOf(String path) =>
      '${path.substring(0, path.length - '.jpg'.length)}_thumb.jpg';
}

/// Photo files on the server. Who may do what is decided there.
abstract interface class PhotoStorage {
  /// Storing a file that is already there succeeds, so retries are safe.
  Future<void> upload(String path, Uint8List jpeg);

  Future<Uint8List> download(String path);

  /// Missing files are ignored.
  Future<void> delete(List<String> paths);
}

/// Photo files on this phone: chosen but not uploaded yet (kept until they
/// are), and a cache of uploaded ones (may be cleared at any time).
abstract interface class PhotoFiles {
  /// A waiting or cached file, or null.
  Future<Uint8List?> read(String path);

  Future<void> saveWaiting(String path, Uint8List jpeg);

  /// Uploaded: the waiting file becomes a cached one.
  Future<void> markUploaded(String path);

  /// Caches a downloaded file and drops the same person's older one.
  Future<void> cache(String path, Uint8List jpeg);

  Future<void> delete(String path);

  Future<void> clearCache();
}

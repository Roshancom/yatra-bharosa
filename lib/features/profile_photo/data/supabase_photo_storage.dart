import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/error/error_mapper.dart';
import '../domain/profile_photo_contracts.dart';

/// [PhotoStorage] on the private `profile-photos` bucket (migration
/// 20261231000200). Its policies let only the owner write, and only the owner
/// and connected family read.
class SupabasePhotoStorage implements PhotoStorage {
  SupabasePhotoStorage(this._client);

  final SupabaseClient _client;

  static const bucket = 'profile-photos';

  /// Long enough for a photo on a slow mobile connection.
  static const _timeout = Duration(seconds: 90);

  Future<T> _call<T>(Future<T> Function(StorageFileApi files) request) =>
      ErrorMapper.guard(() {
        if (_client.auth.currentSession == null) {
          throw const SessionExpiredFailure('No session for photos');
        }
        return request(_client.storage.from(bucket)).timeout(_timeout);
      });

  @override
  Future<void> upload(String path, Uint8List jpeg) => _call((files) async {
    try {
      await files.uploadBinary(
        path,
        jpeg,
        fileOptions: const FileOptions(contentType: 'image/jpeg'),
      );
    } on StorageException catch (e) {
      // Already there: an earlier attempt arrived but its answer was lost.
      if (e.statusCode != '409' && e.error != 'Duplicate') rethrow;
    }
  });

  @override
  Future<Uint8List> download(String path) =>
      _call((files) => files.download(path));

  @override
  Future<void> delete(List<String> paths) =>
      _call((files) => files.remove(paths));
}

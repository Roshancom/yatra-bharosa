import 'dart:typed_data';

import 'package:yatra_bharosa/core/database/key_value_store.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/profile_photo/domain/profile_photo_contracts.dart';

/// Photo files "on the server", with a switch for network trouble.
class FakePhotoStorage implements PhotoStorage {
  final files = <String, Uint8List>{};
  bool offline = false;
  int downloads = 0;

  void _check() {
    if (offline) throw const NetworkFailure();
  }

  @override
  Future<void> upload(String path, Uint8List jpeg) async {
    _check();
    files.putIfAbsent(path, () => jpeg);
  }

  @override
  Future<Uint8List> download(String path) async {
    _check();
    downloads++;
    return files[path] ?? (throw const NotFoundFailure());
  }

  @override
  Future<void> delete(List<String> paths) async {
    _check();
    paths.forEach(files.remove);
  }
}

class InMemoryKeyValueStore implements KeyValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

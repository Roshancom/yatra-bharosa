import 'dart:async';
import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/database/key_value_store.dart';
import '../../../core/error/app_failure.dart';
import '../../auth/domain/entities/user_profile.dart';
import '../../auth/domain/repositories/profile_repository.dart';
import '../../family/domain/sharing/sync_status.dart';
import 'photo_processor.dart';
import 'profile_photo_contracts.dart';

/// A photo change that the server does not have yet.
class PendingPhoto {
  const PendingPhoto({required this.id, this.path, this.obsolete = const {}});

  final String id;

  /// The new photo, or null when the photo was removed.
  final String? path;

  /// Photos to delete on the server once the change is saved there.
  final Set<String> obsolete;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'obsolete': obsolete.toList(),
  };

  factory PendingPhoto.fromJson(Map<String, Object?> json) => PendingPhoto(
    id: json['id']! as String,
    path: json['path'] as String?,
    obsolete: {...(json['obsolete']! as List).cast<String>()},
  );
}

/// Changes the signed-in user's photo, offline-first: the change is kept on
/// the phone at once and [syncNow] sends it, now or after a restart.
///
/// Order on the server: upload the new files, point the profile at them, then
/// delete the old ones, so the profile never points at a missing file. Every
/// step can be repeated, so an interrupted pass simply starts again.
class ProfilePhotoSync {
  ProfilePhotoSync({
    required this._userId,
    required this._store,
    required this._files,
    required this._storage,
    required this._profiles,
    required this._onSaved,
  });

  final String _userId;
  final KeyValueStore _store;
  final PhotoFiles _files;
  final PhotoStorage _storage;
  final ProfileRepository _profiles;

  /// Called with the profile as the server now has it.
  final void Function(UserProfile profile) _onSaved;

  final _changes = StreamController<PendingPhoto?>.broadcast();
  Future<void> _lock = Future.value();

  String get _key => 'profile_photo.pending.v1.$_userId';

  Stream<PendingPhoto?> watchPending() async* {
    // Listens before reading, so no change in between is missed.
    final changes = StreamController<PendingPhoto?>();
    final sub = _changes.stream.listen(changes.add);
    try {
      yield await _read();
      yield* changes.stream;
    } finally {
      await sub.cancel();
    }
  }

  Future<void> replace(ProcessedPhoto photo) async {
    final path = PhotoPath.create(_userId, const Uuid().v7());
    await _files.saveWaiting(path, photo.full);
    await _files.saveWaiting(PhotoPath.thumbnailOf(path), photo.thumbnail);
    await _change(path);
  }

  Future<void> remove() => _change(null);

  Future<void> _change(String? path) async {
    final previous = await _locked(() async {
      final before = await _read();
      await _write(
        PendingPhoto(
          id: const Uuid().v4(),
          path: path,
          // The replaced photo may already be (partly) uploaded.
          obsolete: {...?before?.obsolete, ?before?.path},
        ),
      );
      return before;
    });
    if (previous?.path case final old?) await _deleteLocal(old);
  }

  Future<SyncPassResult> syncNow() async {
    try {
      final change = await _read();
      if (change == null) return const SyncPassResult();

      if (change.path case final path?) {
        final thumbnailPath = PhotoPath.thumbnailOf(path);
        final full = await _files.read(path);
        final thumbnail = await _files.read(thumbnailPath);
        if (full == null || thumbnail == null) {
          // Replaced meanwhile, or the phone's storage was cleared: there is
          // nothing left to send.
          await _finish(change);
          return const SyncPassResult();
        }
        await _storage.upload(path, full);
        await _storage.upload(thumbnailPath, thumbnail);
      }

      var profile = await _profiles.fetchMyProfile(_userId);
      if (profile == null) throw const NotFoundFailure('No profile for photo');
      final old = profile.photoPath;
      final obsolete = {
        ...change.obsolete,
        if (old != null && old != change.path) old,
      };
      // Remembered before the profile changes, so the old files are deleted
      // even when the app is closed in between.
      final current = await _ifCurrent(
        change,
        () => _write(
          PendingPhoto(id: change.id, path: change.path, obsolete: obsolete),
        ),
      );
      if (!current) return const SyncPassResult(moreWork: true);

      if (old != change.path) {
        profile = await _profiles.updatePhotoPath(_userId, change.path);
      }
      if (obsolete.isNotEmpty) {
        await _storage.delete([
          for (final path in obsolete) ...[path, PhotoPath.thumbnailOf(path)],
        ]);
      }
      if (change.path case final path?) {
        await _files.markUploaded(path);
        await _files.markUploaded(PhotoPath.thumbnailOf(path));
      }
      for (final path in obsolete) {
        await _deleteLocal(path);
      }
      _onSaved(profile);
      return SyncPassResult(moreWork: !await _finish(change));
    } on AppFailure catch (failure) {
      return SyncPassResult(failure: failure);
    }
  }

  /// Clears [change] unless a newer one replaced it; true when cleared.
  Future<bool> _finish(PendingPhoto change) => _ifCurrent(change, () async {
    await _store.delete(_key);
    if (!_changes.isClosed) _changes.add(null);
  });

  Future<bool> _ifCurrent(
    PendingPhoto change,
    Future<void> Function() action,
  ) => _locked(() async {
    if ((await _read())?.id != change.id) return false;
    await action();
    return true;
  });

  /// Runs changes of the stored state one after another.
  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _lock.then((_) => action());
    _lock = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<PendingPhoto?> _read() async {
    final raw = await _store.read(_key);
    return raw == null
        ? null
        : PendingPhoto.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<void> _write(PendingPhoto change) async {
    await _store.write(_key, jsonEncode(change.toJson()));
    if (!_changes.isClosed) _changes.add(change);
  }

  Future<void> _deleteLocal(String path) async {
    await _files.delete(path);
    await _files.delete(PhotoPath.thumbnailOf(path));
  }

  void dispose() => unawaited(_changes.close());
}

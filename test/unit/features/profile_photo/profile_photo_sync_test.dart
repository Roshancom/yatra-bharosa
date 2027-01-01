import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/database/key_value_store.dart';
import 'package:yatra_bharosa/features/family/domain/sharing/sync_scheduler.dart';
import 'package:yatra_bharosa/features/profile_photo/data/device_photo_files.dart';
import 'package:yatra_bharosa/features/profile_photo/domain/photo_processor.dart';
import 'package:yatra_bharosa/features/profile_photo/domain/profile_photo_contracts.dart';
import 'package:yatra_bharosa/features/profile_photo/domain/profile_photo_sync.dart';

import '../../../fakes/fake_connectivity_monitor.dart';
import '../../../fakes/fake_profile_photo.dart';
import '../../../fakes/fake_profile_repository.dart';

ProcessedPhoto _photo(int seed) => ProcessedPhoto(
  full: Uint8List.fromList([seed, 1]),
  thumbnail: Uint8List.fromList([seed, 2]),
);

void main() {
  late Directory folder;
  late AppDatabase db;
  late FakePhotoStorage server;
  late FakeProfileRepository profiles;
  late DevicePhotoFiles files;
  late ProfilePhotoSync sync;
  late List<String?> saved;

  /// As when the app starts: only the disk and the server are kept.
  ProfilePhotoSync open() {
    files = DevicePhotoFiles(() async => folder);
    return ProfilePhotoSync(
      userId: 'sita',
      store: KeyValueStore(db),
      files: files,
      storage: server,
      profiles: profiles,
      onSaved: (profile) => saved.add(profile.photoPath),
    );
  }

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('photos');
    db = AppDatabase(NativeDatabase.memory());
    server = FakePhotoStorage();
    profiles = FakeProfileRepository()
      ..seed(FakeProfileRepository.sample('sita'));
    saved = [];
    sync = open();
  });
  tearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });

  void network({required bool online}) {
    server.offline = !online;
    profiles.networkDown = !online;
  }

  Future<PendingPhoto?> pending() => sync.watchPending().first;
  String? serverPath() => profiles.profiles['sita']!.photoPath;

  test('chosen offline: kept on the phone, and uploaded by itself after a '
      'restart once the network returns', () async {
    network(online: false);
    await sync.replace(_photo(1));
    expect((await sync.syncNow()).ok, isFalse);
    final path = (await pending())!.path!;
    expect(await files.read(path), [1, 1], reason: 'shown at once');
    expect(server.files, isEmpty);

    sync = open(); // the app was closed and opened again
    final connectivity = FakeConnectivityMonitor(online: false);
    final scheduler = SyncScheduler(
      sync: sync.syncNow,
      connectivity: connectivity,
    );
    addTearDown(scheduler.dispose);
    await scheduler.start();
    expect((await pending())!.path, path);

    network(online: true);
    connectivity.online = true;
    await sync.watchPending().firstWhere((p) => p == null);
    expect(server.files, {
      path: [1, 1],
      PhotoPath.thumbnailOf(path): [1, 2],
    });
    expect(serverPath(), path);
    expect(saved, [path]);
    // Still on the phone, now as a cached file.
    expect(await files.read(path), [1, 1]);
    await files.clearCache();
    expect(await files.read(path), isNull);
  });

  test('a new photo replaces the old one and deletes its files', () async {
    await sync.replace(_photo(1));
    await sync.syncNow();
    final first = serverPath()!;
    await sync.replace(_photo(2));
    await sync.syncNow();
    final second = serverPath()!;
    expect(second, isNot(first));
    expect(server.files.keys, {second, PhotoPath.thumbnailOf(second)});
    expect(await files.read(first), isNull);
    expect(await pending(), isNull);
  });

  test('changed twice offline: only the last photo is sent', () async {
    network(online: false);
    await sync.replace(_photo(1));
    final first = (await pending())!.path!;
    await sync.replace(_photo(2));
    expect(await files.read(first), isNull);
    network(online: true);
    expect((await sync.syncNow()).ok, isTrue);
    expect(server.files[serverPath()], [2, 1]);
    expect(server.files, hasLength(2));
  });

  test('removing the photo deletes it from the server, also later', () async {
    await sync.replace(_photo(1));
    await sync.syncNow();
    network(online: false);
    await sync.remove();
    expect((await pending())!.path, isNull);
    await sync.syncNow();
    expect(server.files, isNotEmpty);
    network(online: true);
    await sync.syncNow();
    expect(server.files, isEmpty);
    expect(serverPath(), isNull);
    expect(await pending(), isNull);
  });

  test('clearing the cache on sign-out keeps a waiting photo', () async {
    network(online: false);
    await sync.replace(_photo(1));
    await files.cache('ram/x_thumb.jpg', Uint8List.fromList([9]));
    await files.clearCache();
    expect(await files.read('ram/x_thumb.jpg'), isNull);
    expect(await files.read((await pending())!.path!), [1, 1]);
  });
}

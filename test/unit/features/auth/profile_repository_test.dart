import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yatra_bharosa/core/database/app_database.dart';
import 'package:yatra_bharosa/core/database/key_value_store.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/data/local/profile_cache.dart';
import 'package:yatra_bharosa/features/auth/data/profile_repository_impl.dart';
import 'package:yatra_bharosa/features/auth/data/supabase/profile_remote_source.dart';
import 'package:yatra_bharosa/features/auth/domain/entities/user_profile.dart';

class _FakeRemote implements ProfileRemoteSource {
  final rows = <String, Map<String, Object?>>{};
  Object? failWith;
  final inserts = <Map<String, Object?>>[];
  final updates = <Map<String, Object?>>[];

  void _maybeFail() {
    final error = failWith;
    if (error != null) throw error;
  }

  @override
  Future<Map<String, Object?>?> fetch(String userId) async {
    _maybeFail();
    return rows[userId];
  }

  @override
  Future<Map<String, Object?>> insert(Map<String, Object?> row) async {
    _maybeFail();
    inserts.add(row);
    return rows[row['id']! as String] = {
      ...row,
      'phone_e164': '+9779800000001',
    };
  }

  @override
  Future<Map<String, Object?>?> update(
    String userId,
    Map<String, Object?> changes,
  ) async {
    _maybeFail();
    updates.add(changes);
    final row = rows[userId];
    if (row == null) return null;
    return rows[userId] = {...row, ...changes};
  }
}

void main() {
  late AppDatabase db;
  late _FakeRemote remote;
  late ProfileCache cache;
  late DefaultProfileRepository repo;

  const draft = ProfileDraft(
    fullName: '  Sita Sharma ',
    phoneNumber: '+9779841000000',
    city: ' Kathmandu ',
    emergencyContact: '+9779800000000',
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    remote = _FakeRemote();
    cache = ProfileCache(KeyValueStore(db));
    repo = DefaultProfileRepository(remote: remote, cache: cache);
  });
  tearDown(() => db.close());

  test('a user without a profile gets null', () async {
    expect(await repo.fetchMyProfile('u1'), isNull);
  });

  test('createProfile inserts the owner id and trimmed values', () async {
    final profile = await repo.createProfile('u1', draft);
    expect(remote.inserts.single, {
      'id': 'u1',
      'full_name': 'Sita Sharma',
      'contact_phone': '+9779841000000',
      'city': 'Kathmandu',
      'emergency_contact_phone': '+9779800000000',
    });
    expect(
      remote.inserts.single.containsKey('phone_e164'),
      isFalse,
      reason: 'the verified phone is server-managed',
    );
    expect(profile.fullName, 'Sita Sharma');
    expect(profile.verifiedPhone, '+9779800000001');
    expect(await repo.fetchMyProfile('u1'), isNotNull);
  });

  test('updateProfile changes the row and refreshes the cache', () async {
    await repo.createProfile('u1', draft);
    final updated = await repo.updateProfile(
      'u1',
      const ProfileDraft(
        fullName: 'Sita S',
        phoneNumber: '+9779841000000',
        city: 'Pokhara',
      ),
    );
    expect(updated.city, 'Pokhara');
    expect(updated.emergencyContact, isNull);
    expect((await cache.read('u1'))!.city, 'Pokhara');
  });

  test('updating a profile that is not visible fails with NotFound', () async {
    await expectLater(
      repo.updateProfile('u1', draft),
      throwsA(isA<NotFoundFailure>()),
    );
  });

  test('fetch falls back to the cached profile when offline', () async {
    await repo.createProfile('u1', draft);
    remote.failWith = const SocketException('offline');
    final profile = await repo.fetchMyProfile('u1');
    expect(profile!.fullName, 'Sita Sharma');
  });

  test(
    'offline with nothing cached is a NetworkFailure, not a null profile',
    () async {
      remote.failWith = const SocketException('offline');
      await expectLater(
        repo.fetchMyProfile('u1'),
        throwsA(isA<NetworkFailure>()),
      );
    },
  );

  test('a cached profile of another user is never returned', () async {
    await repo.createProfile('u1', draft);
    remote.failWith = const SocketException('offline');
    await expectLater(
      repo.fetchMyProfile('u2'),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('server errors are not hidden by the cache', () async {
    await repo.createProfile('u1', draft);
    remote.failWith = const PostgrestException(
      message: 'denied',
      code: '42501',
    );
    await expectLater(
      repo.fetchMyProfile('u1'),
      throwsA(isA<PermissionDeniedFailure>()),
    );
  });

  test('a duplicate profile is a ConflictFailure', () async {
    remote.failWith = const PostgrestException(message: 'dup', code: '23505');
    await expectLater(
      repo.createProfile('u1', draft),
      throwsA(isA<ConflictFailure>()),
    );
  });

  test('a profile deleted on the server clears the cache', () async {
    await repo.createProfile('u1', draft);
    remote.rows.clear();
    expect(await repo.fetchMyProfile('u1'), isNull);
    expect(await cache.read('u1'), isNull);
  });

  test('clearLocal removes the cached profile', () async {
    await repo.createProfile('u1', draft);
    await repo.clearLocal();
    expect(await cache.read('u1'), isNull);
  });

  test('an unreadable cache entry is discarded instead of crashing', () async {
    final store = KeyValueStore(db);
    await store.write(ProfileCache.key, 'not json');
    expect(await cache.read('u1'), isNull);
    expect(await store.read(ProfileCache.key), isNull);
    await store.write(ProfileCache.key, jsonEncode({'id': 1}));
    expect(await cache.read('u1'), isNull);
  });
}

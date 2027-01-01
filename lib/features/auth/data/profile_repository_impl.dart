import '../../../core/error/app_failure.dart';
import '../../../core/error/error_mapper.dart';
import '../domain/entities/user_profile.dart';
import '../domain/repositories/profile_repository.dart';
import 'local/profile_cache.dart';
import 'supabase/profile_remote_source.dart';

/// Profile storage: Supabase is the source of truth, the local database keeps
/// the last copy for offline starts.
class DefaultProfileRepository implements ProfileRepository {
  DefaultProfileRepository({required this._remote, required this._cache});

  final ProfileRemoteSource _remote;
  final ProfileCache _cache;

  @override
  Future<UserProfile?> fetchMyProfile(String userId) async {
    try {
      final row = await ErrorMapper.guard(() => _remote.fetch(userId));
      if (row == null) {
        await _cache.clear();
        return null;
      }
      final profile = _fromRow(row);
      await _cache.write(profile);
      return profile;
    } on NetworkFailure {
      final cached = await _cache.read(userId);
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Future<UserProfile> createProfile(String userId, ProfileDraft draft) async {
    final row = await ErrorMapper.guard(
      () => _remote.insert({'id': userId, ..._toColumns(draft)}),
    );
    return _store(_fromRow(row));
  }

  @override
  Future<UserProfile> updateProfile(String userId, ProfileDraft draft) =>
      _update(userId, _toColumns(draft));

  @override
  Future<UserProfile> updatePhotoPath(String userId, String? path) =>
      _update(userId, {'photo_path': path});

  Future<UserProfile> _update(
    String userId,
    Map<String, Object?> changes,
  ) async {
    final row = await ErrorMapper.guard(() => _remote.update(userId, changes));
    if (row == null) {
      throw const NotFoundFailure('Profile row not found for update');
    }
    return _store(_fromRow(row));
  }

  @override
  Future<void> clearLocal() => _cache.clear();

  Future<UserProfile> _store(UserProfile profile) async {
    // A failed cache write must not fail a save that succeeded on the server.
    try {
      await _cache.write(profile);
    } on AppFailure {
      // Best effort: the next successful fetch refreshes the cache.
    }
    return profile;
  }

  static Map<String, Object?> _toColumns(ProfileDraft draft) => {
    'full_name': draft.fullName.trim(),
    'contact_phone': draft.phoneNumber,
    'city': draft.city.trim(),
    'emergency_contact_phone': draft.emergencyContact,
  };

  static UserProfile _fromRow(Map<String, Object?> row) => UserProfile(
    id: row['id']! as String,
    fullName: row['full_name']! as String,
    phoneNumber: (row['contact_phone'] as String?) ?? '',
    city: (row['city'] as String?) ?? '',
    emergencyContact: row['emergency_contact_phone'] as String?,
    verifiedPhone: row['phone_e164'] as String?,
    photoPath: row['photo_path'] as String?,
  );
}

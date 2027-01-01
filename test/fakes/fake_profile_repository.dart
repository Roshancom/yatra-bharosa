import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/domain/entities/user_profile.dart';
import 'package:yatra_bharosa/features/auth/domain/repositories/profile_repository.dart';

/// In-memory profile store for tests. Mimics the server: one profile per user
/// id, and (like the real repository) it keeps serving the last profile it
/// saw while the network is down.
class FakeProfileRepository implements ProfileRepository {
  final profiles = <String, UserProfile>{};
  final _cache = <String, UserProfile>{};

  bool networkDown = false;
  int fetchCalls = 0;
  int clearCalls = 0;

  void seed(UserProfile profile) {
    profiles[profile.id] = profile;
    _cache[profile.id] = profile;
  }

  static UserProfile sample(String userId, {String name = 'Sita Sharma'}) =>
      UserProfile(
        id: userId,
        fullName: name,
        phoneNumber: '+9779841000000',
        city: 'Kathmandu',
        emergencyContact: '+9779800000000',
      );

  @override
  Future<UserProfile?> fetchMyProfile(String userId) async {
    fetchCalls++;
    if (networkDown) {
      final cached = _cache[userId];
      if (cached != null) return cached;
      throw const NetworkFailure();
    }
    final profile = profiles[userId];
    if (profile != null) _cache[userId] = profile;
    return profile;
  }

  UserProfile _from(String userId, ProfileDraft draft) => UserProfile(
    id: userId,
    fullName: draft.fullName,
    phoneNumber: draft.phoneNumber,
    city: draft.city,
    emergencyContact: draft.emergencyContact,
    photoPath: profiles[userId]?.photoPath,
  );

  @override
  Future<UserProfile> createProfile(String userId, ProfileDraft draft) async {
    if (networkDown) throw const NetworkFailure();
    if (profiles.containsKey(userId)) {
      throw const ConflictFailure('23505', 'duplicate');
    }
    return profiles[userId] = _cache[userId] = _from(userId, draft);
  }

  @override
  Future<UserProfile> updateProfile(String userId, ProfileDraft draft) async {
    if (networkDown) throw const NetworkFailure();
    if (!profiles.containsKey(userId)) throw const NotFoundFailure();
    return profiles[userId] = _cache[userId] = _from(userId, draft);
  }

  @override
  Future<UserProfile> updatePhotoPath(String userId, String? path) async {
    if (networkDown) throw const NetworkFailure();
    final current = profiles[userId];
    if (current == null) throw const NotFoundFailure();
    return profiles[userId] = _cache[userId] = UserProfile.fromJson({
      ...current.toJson(),
      'photoPath': path,
    });
  }

  @override
  Future<void> clearLocal() async {
    clearCalls++;
    _cache.clear();
  }
}

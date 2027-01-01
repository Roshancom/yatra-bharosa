import '../entities/user_profile.dart';

/// The signed-in user's stored profile (`public.profiles`).
///
/// Reads fall back to the last copy saved on this phone when the network is
/// unavailable, so a returning user is not locked out while offline.
abstract interface class ProfileRepository {
  /// The user's profile, or null if they have not created one yet.
  Future<UserProfile?> fetchMyProfile(String userId);

  Future<UserProfile> createProfile(String userId, ProfileDraft draft);

  Future<UserProfile> updateProfile(String userId, ProfileDraft draft);

  /// Points the profile at another photo file, or at none.
  Future<UserProfile> updatePhotoPath(String userId, String? path);

  /// Removes data cached for the user on this phone (called on sign-out).
  Future<void> clearLocal();
}

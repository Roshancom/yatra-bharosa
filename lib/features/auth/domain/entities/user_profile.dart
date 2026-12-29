/// User profile shared across both Yatri and Abhibhavak modes.
///
/// Stored in `public.profiles`. [phoneNumber] is the number the user typed
/// for their family to see; [verifiedPhone] is the one proven by an SMS code
/// (read-only, set by the server).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.city,
    this.emergencyContact,
    this.verifiedPhone,
  });

  final String id;
  final String fullName;
  final String phoneNumber;
  final String city;
  final String? emergencyContact;
  final String? verifiedPhone;

  String get initial =>
      fullName.trim().isEmpty ? '?' : fullName.trim()[0].toUpperCase();

  Map<String, Object?> toJson() => {
    'id': id,
    'fullName': fullName,
    'phoneNumber': phoneNumber,
    'city': city,
    'emergencyContact': emergencyContact,
    'verifiedPhone': verifiedPhone,
  };

  factory UserProfile.fromJson(Map<String, Object?> json) => UserProfile(
    id: json['id']! as String,
    fullName: json['fullName']! as String,
    phoneNumber: (json['phoneNumber'] as String?) ?? '',
    city: (json['city'] as String?) ?? '',
    emergencyContact: json['emergencyContact'] as String?,
    verifiedPhone: json['verifiedPhone'] as String?,
  );
}

/// What the user edits on the profile form. Phone numbers are already in
/// E.164 form (see `PhoneNumber`).
class ProfileDraft {
  const ProfileDraft({
    required this.fullName,
    required this.phoneNumber,
    required this.city,
    this.emergencyContact,
  });

  final String fullName;
  final String phoneNumber;
  final String city;
  final String? emergencyContact;
}

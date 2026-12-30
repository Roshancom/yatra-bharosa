/// The signed-in account, as far as the app needs to know.
///
/// Holds no tokens: those stay inside the data layer.
class AuthUser {
  const AuthUser({
    required this.id,
    this.email,
    this.phone,
    this.isVerified = false,
  });

  final String id;
  final String? email;

  /// Phone in E.164 form (with "+") once verified by OTP.
  final String? phone;

  /// True once the email address (or phone number) was confirmed by a code.
  final bool isVerified;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.id == id &&
      other.email == email &&
      other.phone == phone &&
      other.isVerified == isVerified;

  @override
  int get hashCode => Object.hash(id, email, phone, isVerified);
}

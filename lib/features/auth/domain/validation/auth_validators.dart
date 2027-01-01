import 'phone_number.dart';

/// Form validators shared by the auth screens. Each returns an error message,
/// or null when the value is acceptable. Server-side rules still apply.
abstract final class AuthValidators {
  static const minPasswordLength = 8;
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  static String? email(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address';
    if (email.length > 254 || !_email.hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? loginPassword(String? value) =>
      (value == null || value.isEmpty) ? 'Enter your password' : null;

  static String? newPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Choose a password';
    if (password.length < minPasswordLength) {
      return 'Use at least $minPasswordLength characters';
    }
    if (password.length > 72) return 'Use at most 72 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  static String? Function(String?) confirmPassword(
    String Function() original,
  ) =>
      (value) => (value ?? '') == original() ? null : 'Passwords do not match';

  /// Removes spaces, line breaks and dashes that come along when a code is
  /// copied from an email (e.g. " 123 456\n" or "123-456").
  static String normalizeCode(String? value) =>
      (value ?? '').replaceAll(RegExp(r'[\s-]'), '');

  /// Verification codes are numeric; Supabase allows 6 to 10 digits.
  static String? code(String? value, {String source = 'email'}) {
    final code = normalizeCode(value);
    if (code.isEmpty) return 'Enter the code from your $source';
    if (!RegExp(r'^[0-9]{6,10}$').hasMatch(code)) {
      return 'The code is 6 to 10 digits';
    }
    return null;
  }

  static String? fullName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Enter your full name';
    if (name.length > 100) return 'Use at most 100 characters';
    return null;
  }

  static String? requiredPhone(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Enter your phone number';
    return PhoneNumber.tryNormalize(value) == null
        ? 'Enter a valid number, e.g. +977 98XXXXXXXX'
        : null;
  }

  static String? optionalPhone(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return PhoneNumber.tryNormalize(value) == null
        ? 'Enter a valid number, e.g. +977 98XXXXXXXX'
        : null;
  }

  static String? city(String? value) {
    final city = (value ?? '').trim();
    if (city.isEmpty) return 'Enter your permanent address';
    if (city.length > 80) return 'Use at most 80 characters';
    return null;
  }
}

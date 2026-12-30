/// Phone number normalisation to E.164 (`+9779812345678`).
///
/// The app is built for Nepal, so a bare 10-digit mobile number starting with
/// 9 is read as a Nepali number. Anything else must include its country code.
abstract final class PhoneNumber {
  static final _e164 = RegExp(r'^\+[1-9][0-9]{6,14}$');

  /// Returns the E.164 form, or null if [input] cannot be read as a phone
  /// number.
  static String? tryNormalize(String? input) {
    final trimmed = (input ?? '').trim();
    if (trimmed.isEmpty) return null;
    final hasPlus = trimmed.startsWith('+');
    var digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (!hasPlus) {
      if (digits.startsWith('00')) {
        digits = digits.substring(2);
      } else if (digits.length == 10 && digits.startsWith('9')) {
        digits = '977$digits';
      } else if (digits.length == 11 && digits.startsWith('09')) {
        digits = '977${digits.substring(1)}';
      } else {
        return null;
      }
    }
    final candidate = '+$digits';
    return _e164.hasMatch(candidate) ? candidate : null;
  }
}

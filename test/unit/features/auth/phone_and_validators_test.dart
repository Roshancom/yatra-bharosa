import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/app/router/app_routes.dart';
import 'package:yatra_bharosa/features/auth/domain/validation/auth_validators.dart';
import 'package:yatra_bharosa/features/auth/domain/validation/phone_number.dart';

void main() {
  group('PhoneNumber.tryNormalize', () {
    test('keeps valid E.164 numbers and strips formatting', () {
      expect(PhoneNumber.tryNormalize('+977 9841-000000'), '+9779841000000');
      expect(PhoneNumber.tryNormalize(' +1 (415) 555-2671 '), '+14155552671');
    });

    test('reads a bare Nepali mobile number', () {
      expect(PhoneNumber.tryNormalize('9841000000'), '+9779841000000');
      expect(PhoneNumber.tryNormalize('09841000000'), '+9779841000000');
    });

    test('accepts 00 international prefix', () {
      expect(PhoneNumber.tryNormalize('009779841000000'), '+9779841000000');
    });

    test('rejects numbers it cannot place', () {
      for (final bad in [
        null,
        '',
        '   ',
        'abc',
        '12345',
        '+0123456789',
        '98410',
        '+123',
      ]) {
        expect(PhoneNumber.tryNormalize(bad), isNull, reason: '$bad');
      }
    });
  });

  group('AuthValidators', () {
    test('email', () {
      expect(AuthValidators.email('sita@example.com'), isNull);
      expect(AuthValidators.email('  sita@example.com  '), isNull);
      for (final bad in [
        null,
        '',
        'sita',
        'sita@',
        'sita@example',
        'a b@c.com',
      ]) {
        expect(AuthValidators.email(bad), isNotNull, reason: '$bad');
      }
    });

    test('new password needs length, a letter and a digit', () {
      expect(AuthValidators.newPassword('Passw0rd!'), isNull);
      expect(AuthValidators.newPassword('short1'), contains('at least 8'));
      expect(
        AuthValidators.newPassword('onlyletters'),
        contains('letter and one number'),
      );
      expect(
        AuthValidators.newPassword('12345678'),
        contains('letter and one number'),
      );
      expect(AuthValidators.newPassword(''), isNotNull);
      expect(
        AuthValidators.newPassword('a1${'x' * 80}'),
        contains('at most 72'),
      );
    });

    test('login password only requires something to be entered', () {
      expect(AuthValidators.loginPassword('x'), isNull);
      expect(AuthValidators.loginPassword(''), isNotNull);
    });

    test('confirm password compares with the original', () {
      final check = AuthValidators.confirmPassword(() => 'Passw0rd!');
      expect(check('Passw0rd!'), isNull);
      expect(check('different'), 'Passwords do not match');
    });

    test('verification code is 6 to 10 digits', () {
      expect(AuthValidators.code('123456'), isNull);
      expect(AuthValidators.code(' 12345678 '), isNull);
      for (final bad in ['', '12345', '12345678901', '12a456']) {
        expect(AuthValidators.code(bad), isNotNull, reason: bad);
      }
    });

    test('profile fields', () {
      expect(AuthValidators.fullName('Sita Sharma'), isNull);
      expect(AuthValidators.fullName('  '), isNotNull);
      expect(AuthValidators.city('Pokhara'), isNull);
      expect(AuthValidators.city(''), isNotNull);
      expect(AuthValidators.requiredPhone('+977 9841000000'), isNull);
      expect(AuthValidators.requiredPhone(''), 'Enter your phone number');
      expect(AuthValidators.requiredPhone('123'), contains('valid number'));
      expect(AuthValidators.optionalPhone(''), isNull);
      expect(AuthValidators.optionalPhone('9841000000'), isNull);
      expect(AuthValidators.optionalPhone('nope'), isNotNull);
    });
  });

  group('pasted codes and emails', () {
    test('normalizeCode drops spaces, line breaks and dashes', () {
      expect(AuthValidators.normalizeCode(' 123 456\n'), '123456');
      expect(AuthValidators.normalizeCode('123-456'), '123456');
      expect(AuthValidators.code(' 123 456 '), isNull);
    });

    test('emailFromQuery strips an appended query or fragment', () {
      expect(AppRoutes.emailFromQuery('a@b.com?code=xyz'), 'a@b.com');
      expect(AppRoutes.emailFromQuery(' a@b.com#x '), 'a@b.com');
      expect(AppRoutes.emailFromQuery(null), '');
    });
  });
}

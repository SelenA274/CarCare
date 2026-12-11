// Traceability: PRD FR-001 (validation of missing / invalid data), NFR-10, D5.
import 'package:car_care/features/auth/domain/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthValidators.email', () {
    test('rejects empty and whitespace-only input', () {
      expect(AuthValidators.email(null), AuthFieldError.emailRequired);
      expect(AuthValidators.email(''), AuthFieldError.emailRequired);
      expect(AuthValidators.email('   '), AuthFieldError.emailRequired);
    });

    test('rejects malformed addresses', () {
      for (final value in [
        'noa',
        'noa@',
        '@example.com',
        'noa@example',
        'n oa@example.com',
      ]) {
        expect(
          AuthValidators.email(value),
          AuthFieldError.emailInvalid,
          reason: value,
        );
      }
    });

    test('accepts valid addresses, ignoring surrounding spaces', () {
      expect(AuthValidators.email('noa.levi@example.com'), isNull);
      expect(AuthValidators.email('  noa@example.co.il '), isNull);
    });
  });

  group('AuthValidators.password', () {
    test('minimum length is the Firebase default of 6 (D5)', () {
      expect(AuthValidators.minPasswordLength, 6);
    });

    test('rejects an empty password in both modes', () {
      expect(
        AuthValidators.password('', isRegistration: true),
        AuthFieldError.passwordRequired,
      );
      expect(
        AuthValidators.password(null, isRegistration: false),
        AuthFieldError.passwordRequired,
      );
    });

    test('registration rejects passwords shorter than 6 characters', () {
      expect(
        AuthValidators.password('12345', isRegistration: true),
        AuthFieldError.passwordTooShort,
      );
      expect(AuthValidators.password('123456', isRegistration: true), isNull);
    });

    test('sign-in checks presence only, not the length rule', () {
      expect(AuthValidators.password('123', isRegistration: false), isNull);
    });
  });
}

// Traceability: PRD FR-001 / US-01 AC-2, FR-002 / US-01 AC-3,
// FR-003 / US-01 AC-4, FR-032 / US-01 AC-6.
import 'package:car_care/features/auth/data/firebase_auth_error_mapper.dart';
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sign-in (FR-002, AC-3: never reveal whether the account exists)', () {
    for (final code in [
      'invalid-credential',
      'INVALID_LOGIN_CREDENTIALS',
      'user-not-found',
      'wrong-password',
      'user-disabled',
    ]) {
      test('$code -> invalidCredentials', () {
        expect(
          mapFirebaseAuthErrorCode(code, AuthOperation.signIn),
          AuthFailure.invalidCredentials,
        );
      });
    }
  });

  group('registration (FR-001, AC-2)', () {
    test('email-already-in-use -> emailAlreadyInUse', () {
      expect(
        mapFirebaseAuthErrorCode(
          'email-already-in-use',
          AuthOperation.register,
        ),
        AuthFailure.emailAlreadyInUse,
      );
    });

    test('weak-password and policy violations -> weakPassword', () {
      for (final code in [
        'weak-password',
        'password-does-not-meet-requirements',
      ]) {
        expect(
          mapFirebaseAuthErrorCode(code, AuthOperation.register),
          AuthFailure.weakPassword,
        );
      }
    });
  });

  group('password reset (FR-003, AC-4: neutral confirmation)', () {
    test('user-not-found is treated as success', () {
      expect(
        mapFirebaseAuthErrorCode('user-not-found', AuthOperation.passwordReset),
        isNull,
      );
    });
  });

  group('shared codes, every operation', () {
    for (final op in AuthOperation.values) {
      test('$op: network-request-failed -> network (FR-032, AC-6)', () {
        expect(
          mapFirebaseAuthErrorCode('network-request-failed', op),
          AuthFailure.network,
        );
      });
      test('$op: too-many-requests -> tooManyRequests', () {
        expect(
          mapFirebaseAuthErrorCode('too-many-requests', op),
          AuthFailure.tooManyRequests,
        );
      });
      test('$op: invalid-email -> invalidEmail', () {
        expect(
          mapFirebaseAuthErrorCode('invalid-email', op),
          AuthFailure.invalidEmail,
        );
      });
      test('$op: unrecognised code -> unknown', () {
        expect(
          mapFirebaseAuthErrorCode('internal-error', op),
          AuthFailure.unknown,
        );
      });
    }
  });

  test('a sign-in-only code does not leak into registration', () {
    expect(
      mapFirebaseAuthErrorCode('wrong-password', AuthOperation.register),
      AuthFailure.unknown,
    );
  });
}

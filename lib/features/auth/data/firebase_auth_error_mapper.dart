import '../domain/auth_failure.dart';

/// The operation during which a Firebase Authentication error occurred.
enum AuthOperation { signIn, register, passwordReset, account }

/// Maps a Firebase Authentication error code to an [AuthFailure].
///
/// Pure function so it can be unit-tested without Firebase.
///
/// Rules (PRD FR-001, FR-002, FR-003, FR-032):
/// * Every sign-in error that could tell "no such account" apart from
///   "wrong password" maps to [AuthFailure.invalidCredentials].
/// * For password reset, `user-not-found` returns `null` (treated as success)
///   so the confirmation stays neutral.
AuthFailure? mapFirebaseAuthErrorCode(String code, AuthOperation operation) {
  switch (code) {
    case 'network-request-failed':
      return AuthFailure.network;
    case 'too-many-requests':
      return AuthFailure.tooManyRequests;
    case 'invalid-email':
      // Neither revealing nor sensitive: it is about the typed text only.
      return AuthFailure.invalidEmail;
  }

  switch (operation) {
    case AuthOperation.signIn:
      return switch (code) {
        'invalid-credential' ||
        'INVALID_LOGIN_CREDENTIALS' ||
        'user-not-found' ||
        'wrong-password' ||
        'user-disabled' => AuthFailure.invalidCredentials,
        _ => AuthFailure.unknown,
      };
    case AuthOperation.register:
      return switch (code) {
        'email-already-in-use' => AuthFailure.emailAlreadyInUse,
        'weak-password' ||
        'password-does-not-meet-requirements' => AuthFailure.weakPassword,
        _ => AuthFailure.unknown,
      };
    case AuthOperation.passwordReset:
      return switch (code) {
        'user-not-found' || 'user-disabled' => null,
        _ => AuthFailure.unknown,
      };
    case AuthOperation.account:
      return switch (code) {
        // The confirmation is too old: the password must be entered again.
        'requires-recent-login' ||
        'user-mismatch' ||
        'invalid-credential' ||
        'wrong-password' => AuthFailure.invalidCredentials,
        _ => AuthFailure.unknown,
      };
  }
}

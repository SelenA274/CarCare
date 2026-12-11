/// Provider-independent authentication failures shown to the user.
///
/// The presentation layer only knows these values, never raw Firebase error
/// codes, so messages stay localized and never leak internal details
/// (PRD NFR-12).
enum AuthFailure {
  /// Wrong email/password combination, or the account cannot be used.
  ///
  /// Deliberately one value for "no such user" and "wrong password", so the
  /// UI cannot reveal whether an account exists (PRD FR-002, US-01 AC-3).
  invalidCredentials,

  /// Registration with an email that already has an account
  /// (PRD FR-001, US-01 AC-2).
  emailAlreadyInUse,

  /// The authentication service rejected the password (PRD FR-001).
  weakPassword,

  /// The authentication service rejected the email format.
  invalidEmail,

  /// No network connection or the request did not reach the service
  /// (PRD FR-032, US-01 AC-6).
  network,

  /// The authentication service temporarily blocked further attempts.
  tooManyRequests,

  /// Anything else. Shown as a generic, retryable message.
  unknown,
}

/// Thrown by [AuthRepository] implementations when an operation fails.
class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException($failure)';
}

/// Client-side validation results for the authentication form.
///
/// These checks only give fast feedback. The authentication service
/// validates again on the server, which remains the source of truth.
enum AuthFieldError {
  emailRequired,
  emailInvalid,
  passwordRequired,
  passwordTooShort,
}

/// Pure validators for SCR-01 (PRD FR-001, NFR-10).
abstract final class AuthValidators {
  /// Firebase Authentication's default minimum password length.
  ///
  /// Decision D5: no additional password rules are invented; the project
  /// uses Firebase's default policy.
  static const int minPasswordLength = 6;

  // Deliberately permissive: one "@", no spaces, a dot in the domain.
  // Exact address validity is decided by the authentication service.
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static AuthFieldError? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return AuthFieldError.emailRequired;
    if (!_emailPattern.hasMatch(trimmed)) return AuthFieldError.emailInvalid;
    return null;
  }

  /// In sign-in mode only presence is checked, so the screen never hints
  /// at the password rules of an existing account.
  static AuthFieldError? password(
    String? value, {
    required bool isRegistration,
  }) {
    final password = value ?? '';
    if (password.isEmpty) return AuthFieldError.passwordRequired;
    if (isRegistration && password.length < minPasswordLength) {
      return AuthFieldError.passwordTooShort;
    }
    return null;
  }
}

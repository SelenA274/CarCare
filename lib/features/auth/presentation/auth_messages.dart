import '../../../l10n/app_localizations.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_validators.dart';

/// Localized text for authentication failures and validation errors.
///
/// Keeps the domain layer free of UI strings (PRD NFR-17).
extension AuthMessages on AppLocalizations {
  String authFailureMessage(AuthFailure failure) => switch (failure) {
    AuthFailure.invalidCredentials => errorInvalidCredentials,
    AuthFailure.emailAlreadyInUse => errorEmailAlreadyInUse,
    AuthFailure.weakPassword => errorWeakPassword,
    AuthFailure.invalidEmail => validationEmailInvalid,
    AuthFailure.network => errorNetwork,
    AuthFailure.tooManyRequests => errorTooManyRequests,
    AuthFailure.unknown => errorUnknown,
  };

  String authFieldErrorMessage(AuthFieldError error) => switch (error) {
    AuthFieldError.emailRequired => validationEmailRequired,
    AuthFieldError.emailInvalid => validationEmailInvalid,
    AuthFieldError.passwordRequired => validationPasswordRequired,
    AuthFieldError.passwordTooShort => validationPasswordTooShort(
      AuthValidators.minPasswordLength,
    ),
  };
}

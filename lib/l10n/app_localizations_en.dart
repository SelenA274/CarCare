// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'CarCare';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authShowPassword => 'Show password';

  @override
  String get authHidePassword => 'Hide password';

  @override
  String get authForgotPasswordLink => 'Forgot password?';

  @override
  String get authSignInButton => 'Sign in';

  @override
  String get authRegisterButton => 'Create account';

  @override
  String get authNoAccountPrompt => 'Don\'t have an account?';

  @override
  String get authRegisterLink => 'Sign up';

  @override
  String get authHaveAccountPrompt => 'Already have an account?';

  @override
  String get authSignInLink => 'Sign in';

  @override
  String get authInternetNotice =>
      'CarCare requires an internet connection. Your data is saved in your account and available on any device.';

  @override
  String get authSubmitting => 'Working, please wait';

  @override
  String get validationEmailRequired => 'Enter an email address';

  @override
  String get validationEmailInvalid => 'Enter a valid email address';

  @override
  String get validationPasswordRequired => 'Enter a password';

  @override
  String validationPasswordTooShort(int minLength) {
    return 'Password must be at least $minLength characters';
  }

  @override
  String get errorInvalidCredentials =>
      'Incorrect email or password. Please try again.';

  @override
  String get errorEmailAlreadyInUse =>
      'An account with this email already exists. You can sign in or reset your password.';

  @override
  String get errorWeakPassword =>
      'This password does not meet the requirements. Please choose another one.';

  @override
  String get errorNetwork =>
      'No internet connection. Check your connection and try again.';

  @override
  String get errorTooManyRequests =>
      'Too many attempts. Please try again later.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get resetTitle => 'Reset password';

  @override
  String get resetDescription =>
      'Enter your account email and we will send you a link to reset your password.';

  @override
  String get resetSendButton => 'Send reset link';

  @override
  String get resetConfirmation =>
      'If an account exists for this email, a password reset link has been sent to it. If the link expires, you can request a new one with \"Forgot password?\" on the sign-in screen.';

  @override
  String get resetSentTitle => 'Check your email';

  @override
  String get resetSentDescription =>
      'Open the link in the email to choose a new password. It can take a few minutes to arrive, so check your spam folder too.';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get dashboardEmptyTitle => 'No vehicles yet';

  @override
  String get dashboardEmptyBody =>
      'Your vehicle details will appear here. To get started, add a vehicle.';

  @override
  String get dashboardAddVehicle => 'Add vehicle';

  @override
  String get authSignInTitle => 'Welcome back';

  @override
  String get authSignInSubtitle => 'Sign in to your CarCare account';

  @override
  String get authRegisterTitle => 'Create account';

  @override
  String get authRegisterSubtitle => 'All your car information in one place';

  @override
  String get resetBackToSignIn => 'Back to sign in';

  @override
  String get dashboardAddVehicleComingSoon =>
      'Adding a vehicle will be available soon.';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String appearanceTooltip(String mode) {
    return 'Appearance: $mode';
  }

  @override
  String get accountMenuTooltip => 'Account';

  @override
  String get signOutMenuItem => 'Sign out';

  @override
  String get signOutDialogTitle => 'Sign out?';

  @override
  String get signOutDialogBody =>
      'You can sign in again at any time with your email and password. Your account and data are kept.';

  @override
  String get signOutCancel => 'Cancel';

  @override
  String get signOutConfirm => 'Sign out';
}

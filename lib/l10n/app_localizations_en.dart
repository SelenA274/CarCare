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

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get dashboardMyVehicles => 'My vehicles';

  @override
  String get dashboardSelectedVehicle => 'Selected vehicle';

  @override
  String get dashboardVehicleDetails => 'Vehicle details';

  @override
  String get dashboardNoActiveTitle => 'No active vehicles';

  @override
  String get garageLoading => 'Loading vehicles';

  @override
  String garageLoadFailed(String reason) {
    return 'Your vehicles couldn\'t be loaded. $reason';
  }

  @override
  String get garageTabActive => 'Active';

  @override
  String get garageTabArchived => 'Archive';

  @override
  String get garageEmptyActiveBody => 'Vehicles you add appear here.';

  @override
  String get garageEmptyArchivedTitle => 'No archived vehicles';

  @override
  String get garageEmptyArchivedBody =>
      'Archived vehicles appear here with their history.';

  @override
  String vehicleMenuTooltip(String name) {
    return 'Actions for $name';
  }

  @override
  String get vehicleActionEdit => 'Edit';

  @override
  String get vehicleActionArchive => 'Archive';

  @override
  String get vehicleActionDelete => 'Delete permanently';

  @override
  String get vehicleActionUpdateOdometer => 'Update mileage';

  @override
  String get vehicleArchivedBadge => 'Archived';

  @override
  String get vehicleFormAddTitle => 'Add vehicle';

  @override
  String get vehicleFormEditTitle => 'Edit vehicle';

  @override
  String get vehicleFormRequiredNote => 'Fields marked * are required.';

  @override
  String get vehicleFormSave => 'Save';

  @override
  String get vehicleFormSaving => 'Saving, please wait';

  @override
  String get vehicleMakeLabel => 'Make';

  @override
  String get vehicleModelLabel => 'Model';

  @override
  String get vehicleYearLabel => 'Year';

  @override
  String get vehicleLicensePlateLabel => 'Licence plate';

  @override
  String get vehicleOdometerLabel => 'Mileage (km)';

  @override
  String get vehicleFuelTypeLabel => 'Fuel type';

  @override
  String get vehicleInsuranceExpiryLabel => 'Insurance expiry';

  @override
  String get vehicleLicenseExpiryLabel => 'Vehicle licence expiry';

  @override
  String get vehicleNotSpecified => 'Not specified';

  @override
  String get vehicleDateClear => 'Clear date';

  @override
  String vehicleOdometerValue(String value) {
    return '$value km';
  }

  @override
  String get fuelTypePetrol => 'Petrol';

  @override
  String get fuelTypeDiesel => 'Diesel';

  @override
  String get fuelTypeHybrid => 'Hybrid';

  @override
  String get fuelTypeElectric => 'Electric';

  @override
  String get vehicleMakeRequired => 'Enter the make';

  @override
  String get vehicleModelRequired => 'Enter the model';

  @override
  String get vehicleYearRequired => 'Enter the year';

  @override
  String get vehicleYearInvalid => 'Enter a 4-digit year';

  @override
  String get vehicleOdometerInvalid => 'Enter a whole number';

  @override
  String get vehicleOdometerNegative => 'Mileage can\'t be negative';

  @override
  String vehicleSaveFailed(String reason) {
    return 'The vehicle wasn\'t saved. $reason What you entered is still in the form.';
  }

  @override
  String vehicleImageUploadFailed(String reason) {
    return 'The photo couldn\'t be uploaded, so the vehicle wasn\'t saved. $reason Try again, or remove the photo to save without it.';
  }

  @override
  String get vehicleSaved => 'Vehicle saved';

  @override
  String get vehicleImageLabel => 'Photo (optional)';

  @override
  String get vehicleImageHint => 'JPG or PNG, up to 10 MB.';

  @override
  String get vehicleImageTakePhoto => 'Take photo';

  @override
  String get vehicleImageChooseFromGallery => 'Choose from gallery';

  @override
  String get vehicleImageRemoveSelected => 'Remove selected photo';

  @override
  String get vehicleImagePending => 'The new photo is saved with the vehicle.';

  @override
  String get vehicleImageUnavailable =>
      'Photos aren\'t available in this version of the app because file storage isn\'t set up. You can save the vehicle without a photo.';

  @override
  String vehicleImageSemantics(String name) {
    return 'Photo of $name';
  }

  @override
  String get vehicleImageLoadFailed => 'The photo couldn\'t be shown.';

  @override
  String get vehicleArchivedNotice =>
      'This vehicle is archived. Its details and history are kept, and it can\'t be edited.';

  @override
  String get vehicleDetailsSection => 'Vehicle details';

  @override
  String get vehicleDatesSection => 'Important dates';

  @override
  String get vehicleUnavailable =>
      'This vehicle is no longer available. It may have been deleted.';

  @override
  String archiveDialogTitle(String name) {
    return 'Archive $name?';
  }

  @override
  String get archiveDialogBody =>
      'The vehicle moves to the Archive tab and its details and history are kept. An archived vehicle can\'t be edited and gets no active reminders. In this version, an archived vehicle can\'t be restored.';

  @override
  String get archiveConfirm => 'Archive';

  @override
  String get archiveDone => 'Vehicle archived';

  @override
  String archiveFailed(String reason) {
    return 'The vehicle wasn\'t archived. $reason';
  }

  @override
  String deleteDialogTitle(String name) {
    return 'Delete $name permanently?';
  }

  @override
  String get deleteDialogBody =>
      'The vehicle and all data linked to it will be permanently deleted, including its photo and every record saved for it. This can\'t be undone. To keep its history, archive the vehicle instead.';

  @override
  String get deleteConfirm => 'Delete permanently';

  @override
  String get deleteInProgress => 'Deleting the vehicle and its data…';

  @override
  String get deleteDone => 'Vehicle deleted';

  @override
  String get deleteFailedTitle => 'Deletion not completed';

  @override
  String deleteFailedBody(String reason) {
    return '$reason You can try again now. If the vehicle is already hidden, the deletion is also completed the next time the app opens.';
  }

  @override
  String get odometerDialogSave => 'Update';

  @override
  String get odometerUpdated => 'Mileage updated';

  @override
  String odometerUpdateFailed(String reason) {
    return 'The mileage wasn\'t updated. $reason';
  }

  @override
  String get dataErrorNetwork =>
      'The server didn\'t confirm it. Check your internet connection and try again.';

  @override
  String get dataErrorPermission =>
      'You don\'t have permission for this. Sign in again and try again.';

  @override
  String get dataErrorNotFound =>
      'This vehicle no longer exists. It may have been deleted on another device.';

  @override
  String get dataErrorNotAllowed => 'An archived vehicle can\'t be changed.';

  @override
  String get dataErrorFileTooLarge =>
      'The file is larger than 10 MB. Choose a smaller one.';

  @override
  String get dataErrorUnsupportedFile =>
      'This file type isn\'t supported. Choose a JPG or PNG image.';

  @override
  String get dataErrorCamera =>
      'The camera isn\'t available. You can choose a photo from the gallery or continue without one.';

  @override
  String get dataErrorGallery =>
      'There\'s no access to your photos. Allow access in the device settings, or continue without a photo.';

  @override
  String get dataErrorFileStorage => 'File storage isn\'t available right now.';

  @override
  String get dataErrorStorageQuota =>
      'Your file storage is full (100 MB). Delete photos or vehicles you no longer need, then try again.';

  @override
  String get configurationErrorTitle => 'CarCare can\'t start';

  @override
  String get configurationErrorMessage =>
      'This version of the app isn\'t set up correctly, so it won\'t connect to any server. Install the official version of the app.';
}

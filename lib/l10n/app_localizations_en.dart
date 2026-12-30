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
  String languageTooltip(String language) {
    return 'Language: $language';
  }

  @override
  String get languageHebrew => 'עברית';

  @override
  String get languageEnglish => 'English';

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
  String get vehicleTypeLabel => 'Vehicle type';

  @override
  String get vehicleTypePetrol => 'Petrol';

  @override
  String get vehicleTypeDiesel => 'Diesel';

  @override
  String get vehicleTypeHybrid => 'Hybrid';

  @override
  String get vehicleTypePlugInHybrid => 'Plug-in hybrid';

  @override
  String get vehicleTypeElectric => 'Electric';

  @override
  String get vehiclePowertrainLabel => 'Powertrain';

  @override
  String get powertrainElectricPetrol => 'Electric + petrol';

  @override
  String get powertrainElectricDiesel => 'Electric + diesel';

  @override
  String get vehicleBatteryLabel => 'Battery capacity (kWh)';

  @override
  String vehicleBatteryValue(String value) {
    return '$value kWh';
  }

  @override
  String get vehicleTypeRequired => 'Choose the vehicle type';

  @override
  String get vehiclePowertrainRequired => 'Choose the powertrain';

  @override
  String get vehicleBatteryInvalid => 'Enter a number such as 60 or 77.4';

  @override
  String get vehicleBatteryNotPositive =>
      'Battery capacity must be more than 0';

  @override
  String get vehicleBatteryTooLarge => 'Enter up to 1,000 kWh';

  @override
  String get vehicleMakeRequired => 'Enter the make';

  @override
  String get vehicleModelRequired => 'Enter the model';

  @override
  String get vehicleYearRequired => 'Enter the year';

  @override
  String get vehicleYearInvalid => 'Enter a year from 1900 to next year';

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

  @override
  String get recordsLoading => 'Loading records';

  @override
  String recordsLoadFailed(String reason) {
    return 'Couldn\'t load the records. $reason';
  }

  @override
  String get recordDateNotSet => 'Not selected';

  @override
  String get recordDateLabel => 'Date';

  @override
  String get recordDateRequired => 'Choose a date';

  @override
  String get recordDateInFuture => 'The date can\'t be in the future';

  @override
  String get recordOdometerLabel => 'Mileage (km)';

  @override
  String get recordOdometerInvalid => 'Enter whole kilometers, digits only';

  @override
  String get recordOdometerTooLarge => 'Enter a mileage up to 2,000,000 km';

  @override
  String get recordCostLabel => 'Cost (₪)';

  @override
  String get recordAmountInvalid => 'Enter an amount such as 450 or 450.50';

  @override
  String get recordAmountTooManyDecimals =>
      'Use at most 2 digits after the decimal point';

  @override
  String get recordAmountTooLarge => 'Enter an amount up to ₪1,000,000';

  @override
  String get recordFormRequiredNote => 'Fields marked * are required.';

  @override
  String get recordSave => 'Save';

  @override
  String get recordSaving => 'Saving, please wait';

  @override
  String recordSaveFailed(String reason) {
    return 'Not saved. $reason Your entries are still in the form, so you can try again.';
  }

  @override
  String get recordEdit => 'Edit';

  @override
  String get recordDelete => 'Delete';

  @override
  String get recordDeleting => 'Deleting, please wait';

  @override
  String get recordDeleteConfirm => 'Delete';

  @override
  String recordDeleteFailed(String reason) {
    return 'Not deleted. $reason';
  }

  @override
  String get recordUnavailable =>
      'This record no longer exists. It may have been deleted on another device.';

  @override
  String get recordsArchivedReadOnly =>
      'This vehicle is archived. Its records are kept for viewing and can\'t be changed.';

  @override
  String litersValue(String value) {
    return '$value L';
  }

  @override
  String kmPerLiterValue(String value) {
    return '$value km/L';
  }

  @override
  String get dataErrorFiles =>
      'Couldn\'t open the device\'s files. You can save the record without an attachment.';

  @override
  String get dataErrorNoAppToOpen =>
      'No app on this device can open this file.';

  @override
  String get maintenanceTypePeriodic => 'Periodic maintenance';

  @override
  String get maintenanceTypeRepair => 'Repair';

  @override
  String get maintenanceTypeInspection => 'Vehicle inspection';

  @override
  String get maintenanceTypePartReplacement => 'Part replacement';

  @override
  String get maintenanceTypeCustom => 'Custom event';

  @override
  String get maintenanceSourceManual => 'Manual';

  @override
  String get maintenanceSourceInvoice => 'From invoice';

  @override
  String get maintenanceTypeFieldLabel => 'Event type';

  @override
  String get maintenanceTypeRequired => 'Choose an event type';

  @override
  String get maintenanceCostNegative => 'The cost can\'t be negative';

  @override
  String get maintenanceDescriptionLabel => 'Description';

  @override
  String get maintenanceFormAddTitle => 'Add maintenance record';

  @override
  String get maintenanceFormEditTitle => 'Edit maintenance record';

  @override
  String get maintenanceAttachmentLabel => 'Attachment';

  @override
  String get maintenanceAttachmentUnavailable =>
      'Attachments aren\'t available in this version of the app because file storage isn\'t set up. You can save the record without one.';

  @override
  String get maintenanceAttachmentPending => 'Will be uploaded when you save.';

  @override
  String get maintenanceAttachmentWillBeRemoved =>
      'The attachment will be removed when you save.';

  @override
  String get maintenanceAttachmentRemove => 'Remove attachment';

  @override
  String get maintenanceAttachmentChooseFile => 'Choose a file (PDF, JPG, PNG)';

  @override
  String get maintenanceAttachmentHint =>
      'One file per record: JPG, PNG or PDF, up to 10 MB.';

  @override
  String maintenanceAttachmentUploadFailed(String reason) {
    return 'The attachment wasn\'t uploaded, so the record wasn\'t saved. $reason You can try again, or remove the attachment and save without it.';
  }

  @override
  String get maintenanceAttachmentPdf => 'PDF document';

  @override
  String get maintenanceAttachmentOpen => 'Open';

  @override
  String maintenanceAttachmentOpenFailed(String reason) {
    return 'Couldn\'t open the file. $reason';
  }

  @override
  String get maintenanceAttachmentLoadFailed => 'Couldn\'t load the image.';

  @override
  String get maintenanceAttachmentImage => 'Attached image';

  @override
  String get maintenanceSaved => 'Maintenance record saved';

  @override
  String get maintenanceDeleted => 'Maintenance record deleted';

  @override
  String get nextServiceTitle => 'Remind you about the next service?';

  @override
  String get nextServiceBody =>
      'Periodic maintenance is usually due again in about 6 months. You can change the date.';

  @override
  String get nextServiceDateLabel => 'Suggested date';

  @override
  String get nextServiceChangeDate => 'Change date';

  @override
  String get nextServiceAccept => 'Create reminder';

  @override
  String get nextServiceDecline => 'Not now';

  @override
  String nextServiceSaved(String date) {
    return 'Next-service reminder set for $date';
  }

  @override
  String nextServiceFailed(String reason) {
    return 'The reminder wasn\'t saved. $reason';
  }

  @override
  String get maintenanceHistoryTitle => 'Maintenance history';

  @override
  String get maintenanceAdd => 'Add record';

  @override
  String get maintenanceEmptyTitle => 'No maintenance records yet';

  @override
  String get maintenanceEmptyBody =>
      'Record services and repairs to keep this vehicle\'s full history.';

  @override
  String get maintenanceEmptyArchivedBody =>
      'No maintenance was recorded for this vehicle.';

  @override
  String get maintenanceCountLabel => 'Records';

  @override
  String get maintenanceTotalLabel => 'Total cost';

  @override
  String get maintenanceHasAttachment => 'Attachment';

  @override
  String get maintenanceNoCost => 'No cost';

  @override
  String get maintenanceDetailsTitle => 'Maintenance record';

  @override
  String get maintenanceDetailsSection => 'Details';

  @override
  String get maintenanceInvoiceLink => 'Invoice';

  @override
  String get maintenanceInvoiceLinked => 'Linked to a confirmed invoice';

  @override
  String get maintenanceDeleteTitle => 'Delete this maintenance record?';

  @override
  String get maintenanceDeleteBody =>
      'The record and its attachment will be deleted permanently, and its cost will be removed from the expense summary.';

  @override
  String get fuelLogTitle => 'Fuel log';

  @override
  String get fuelAdd => 'Add refuel';

  @override
  String get fuelFormAddTitle => 'Add refuel';

  @override
  String get fuelFormEditTitle => 'Edit refuel';

  @override
  String get fuelLitersLabel => 'Liters';

  @override
  String get fuelAmountLabel => 'Amount paid (₪)';

  @override
  String get fuelOdometerLabel => 'Odometer at refuel (km)';

  @override
  String get fuelFullTankLabel => 'Full tank';

  @override
  String get fuelFullTankHint =>
      'Turn off for a partial refuel. Consumption is calculated from one full tank to the next.';

  @override
  String get fuelLitersRequired => 'Enter the liters';

  @override
  String get fuelLitersInvalid => 'Enter liters such as 40 or 40.5';

  @override
  String get fuelLitersNotPositive => 'Liters must be more than 0';

  @override
  String get fuelLitersTooLarge => 'Enter up to 1,000 liters';

  @override
  String get fuelAmountRequired => 'Enter the amount paid';

  @override
  String get fuelAmountNotPositive => 'The amount must be more than 0';

  @override
  String get fuelOdometerRequired => 'Enter the odometer reading';

  @override
  String get fuelDecreaseTitle => 'Lower than the previous refuel';

  @override
  String fuelDecreaseBody(String odometer, String previous, String date) {
    return 'The odometer you entered ($odometer) is lower than at the previous refuel ($previous on $date). Correct it, or confirm that it is right. A refuel confirmed this way won\'t be used to calculate consumption.';
  }

  @override
  String get fuelDecreaseCorrect => 'Correct it';

  @override
  String get fuelDecreaseConfirm => 'Confirm and save';

  @override
  String get fuelSaved => 'Refuel saved';

  @override
  String get fuelDeleted => 'Refuel deleted';

  @override
  String get fuelDeleteTitle => 'Delete this refuel?';

  @override
  String get fuelConsumptionTitle => 'Fuel consumption';

  @override
  String get fuelLatestConsumption => 'Latest result';

  @override
  String get fuelNotEnoughData => 'Not enough data yet';

  @override
  String get fuelNotEnoughDataBody =>
      'Consumption is calculated between two full-tank refuels. Add refuels with \"Full tank\" on to see it.';

  @override
  String get fuelTrendTitle => 'Trend';

  @override
  String get fuelTrendNotEnough =>
      'Not enough results for a trend yet. A trend is shown from two consumption results.';

  @override
  String get fuelTrendAverage => 'Average';

  @override
  String get fuelTrendChange => 'Change from previous result';

  @override
  String get fuelTrendBetter => 'Better';

  @override
  String get fuelTrendWorse => 'Worse';

  @override
  String get fuelTrendSame => 'No change';

  @override
  String fuelTrendChartLabel(String count) {
    return 'Consumption chart of $count results';
  }

  @override
  String get fuelHistoryTitle => 'Refuels';

  @override
  String get fuelEmptyTitle => 'No refuels yet';

  @override
  String get fuelEmptyBody =>
      'Record each refuel to track fuel consumption and costs.';

  @override
  String get fuelEmptyArchivedBody =>
      'No refuels were recorded for this vehicle.';

  @override
  String get fuelFullTag => 'Full tank';

  @override
  String get fuelPartialTag => 'Partial';

  @override
  String get fuelExcludedDecrease => 'Not used: odometer lower than before';

  @override
  String get expenseCategoryFuel => 'Fuel';

  @override
  String get expenseCategoryMaintenance => 'Maintenance & repairs';

  @override
  String get expenseCategoryInsurance => 'Insurance';

  @override
  String get expenseCategoryLicensing => 'Licensing & fees';

  @override
  String get expenseCategoryTires => 'Tires';

  @override
  String get expenseCategoryOther => 'Other';

  @override
  String get expensesTitle => 'Expenses';

  @override
  String get expenseAdd => 'Add expense';

  @override
  String get expenseFormAddTitle => 'Add expense';

  @override
  String get expenseFormEditTitle => 'Edit expense';

  @override
  String get expenseAmountLabel => 'Amount (₪)';

  @override
  String get expenseCategoryLabel => 'Category';

  @override
  String get expenseVehicleLabel => 'Vehicle';

  @override
  String get expenseNoteLabel => 'Note';

  @override
  String get expenseAmountRequired => 'Enter the amount';

  @override
  String get expenseAmountNotPositive => 'The amount must be more than 0';

  @override
  String get expenseCategoryRequired => 'Choose a category';

  @override
  String get expenseVehicleRequired => 'Choose a vehicle';

  @override
  String get expenseAutoFuelNote =>
      'Refuels from the Fuel log are added to the summary automatically. Use this form only for fuel costs that aren\'t recorded there, so nothing is counted twice.';

  @override
  String get expenseAutoMaintenanceNote =>
      'Costs from the Maintenance history are added to the summary automatically. Use this form only for costs that aren\'t recorded there, so nothing is counted twice.';

  @override
  String get expenseSaved => 'Expense saved';

  @override
  String get expenseDeleted => 'Expense deleted';

  @override
  String get expenseDeleteTitle => 'Delete this expense?';

  @override
  String get expenseDeleteBody =>
      'The expense will be deleted permanently and removed from the summary.';

  @override
  String get expensesMonthlySummary => 'Monthly summary';

  @override
  String get expensesMonthTotal => 'Total for the month';

  @override
  String get expensesPreviousMonth => 'Previous month';

  @override
  String get expensesNextMonth => 'Next month';

  @override
  String get expensesNoData => 'No data';

  @override
  String get expensesNoDataBody =>
      'No expenses, refuels, charging or maintenance costs were recorded for this vehicle in this month.';

  @override
  String get expensesListTitle => 'Expenses list';

  @override
  String get expensesFilterRange => 'Date range';

  @override
  String expensesRangeValue(String start, String end) {
    return '$start – $end';
  }

  @override
  String get expensesFilterReset => 'Show the selected month';

  @override
  String get expensesRangeTotal => 'Total for the range';

  @override
  String get expensesRangeEmpty => 'No expenses in this date range.';

  @override
  String get expensesSourceManual => 'Expense';

  @override
  String get expensesSourceFuel => 'Fuel log';

  @override
  String get expensesSourceMaintenance => 'Maintenance log';

  @override
  String get expensesNoVehicles => 'Add a vehicle to start tracking expenses.';

  @override
  String expensesArchivedVehicle(String name) {
    return '$name (archived)';
  }

  @override
  String get expensesIncludesNote =>
      'Includes refuels, charging and maintenance costs automatically.';

  @override
  String dashboardMonthExpenses(String month) {
    return 'Expenses · $month';
  }

  @override
  String get dashboardAddMaintenance => 'Add maintenance';

  @override
  String get vehicleRecordsSection => 'Records and costs';

  @override
  String get recordDateInvalid => 'Choose a valid date';

  @override
  String recordTextTooLong(int max) {
    return 'Too long (up to $max). Emoji and some symbols count as 2 or more.';
  }

  @override
  String get dashboardScanInvoice => 'Scan invoice';

  @override
  String get invoiceScanTitle => 'Scan invoice';

  @override
  String get invoiceVehicleLabel => 'Vehicle';

  @override
  String get invoiceChooseIntro =>
      'Take a photo of a service invoice or choose a file. We\'ll read the date, type, description and cost, and you\'ll check them before anything is saved.';

  @override
  String get invoiceTakePhoto => 'Take a photo';

  @override
  String get invoiceFileHint => 'JPG, PNG or PDF, up to 10 MB.';

  @override
  String get invoiceEnterManually => 'Enter manually';

  @override
  String get invoiceCameraDenied =>
      'The camera isn\'t available or permission was denied. You can choose a file or enter the details manually.';

  @override
  String get invoiceUnavailable =>
      'Invoice scanning isn\'t available right now because secure file storage isn\'t set up. You can enter the details manually.';

  @override
  String get invoicePrivacyTitle => 'Before your first scan';

  @override
  String get invoicePrivacyBody =>
      'To read the invoice, its image or file is sent to an external AI service (Google Gemini). Only the invoice is sent – not your account details or licence plate. The invoice is also stored privately in your account, and only you can access it. Nothing is saved to your maintenance history until you check and confirm it.';

  @override
  String get invoicePrivacyAgree => 'Agree and send';

  @override
  String get invoicePrivacyDecline => 'Don\'t send';

  @override
  String get invoiceDeclinedTitle => 'The invoice wasn\'t sent';

  @override
  String get invoiceDeclinedBody =>
      'Without your consent the invoice isn\'t sent to the AI service. You can enter the maintenance details manually.';

  @override
  String get invoiceChooseAnother => 'Choose another invoice';

  @override
  String get invoiceUploading => 'Saving the invoice securely…';

  @override
  String get invoiceReading => 'Reading the invoice…';

  @override
  String get invoiceReadingHint => 'This usually takes a few seconds.';

  @override
  String invoiceUploadFailed(String reason) {
    return 'The invoice couldn\'t be saved. $reason';
  }

  @override
  String invoiceReadFailed(String reason) {
    return 'The invoice couldn\'t be read. $reason';
  }

  @override
  String get invoiceReviewIntro =>
      'Check the details read from the invoice and correct them if needed. Nothing is saved until you tap \"Confirm and save\".';

  @override
  String get invoiceAiNotice =>
      'These details were read automatically by AI and may contain mistakes.';

  @override
  String invoiceMissingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count fields couldn\'t be read from the invoice and are marked for manual entry.',
      one: '1 field couldn\'t be read from the invoice and is marked for manual entry.',
    );
    return '$_temp0';
  }

  @override
  String get invoiceFieldNotRead =>
      'Not read from the invoice – enter it manually';

  @override
  String get invoiceConfirmSave => 'Confirm and save';

  @override
  String get invoiceCancelReview => 'Cancel without saving';

  @override
  String get invoiceSaved =>
      'Saved to the maintenance history as \"From invoice\"';

  @override
  String get invoiceDiscardTitle => 'Leave without saving?';

  @override
  String get invoiceDiscardBody =>
      'No maintenance record will be created from this invoice.';

  @override
  String get invoiceDiscardConfirm => 'Leave without saving';

  @override
  String get invoiceKeepReviewing => 'Keep reviewing';

  @override
  String get invoicePreviewLabel => 'The invoice';

  @override
  String get aiErrorNetwork =>
      'There\'s no connection to the AI service. Check your internet connection and try again.';

  @override
  String get aiErrorTimeout =>
      'The AI service didn\'t answer in time. You can try again.';

  @override
  String get aiErrorUnavailable =>
      'The AI service isn\'t available right now. Try again later.';

  @override
  String get aiErrorQuota =>
      'The AI service has reached its usage limit for now. Try again later.';

  @override
  String get aiErrorRateLimited =>
      'Too many requests in a short time. Wait a minute and try again.';

  @override
  String get aiErrorBlocked => 'The AI service couldn\'t process this request.';

  @override
  String get aiErrorInvalidResponse =>
      'The AI service\'s answer couldn\'t be used. You can try again.';

  @override
  String get aiErrorNotConfigured =>
      'The AI service isn\'t set up in this version of the app.';

  @override
  String get maintenanceInvoiceOriginal => 'Original invoice';

  @override
  String get invoiceViewOriginal => 'View invoice';

  @override
  String get invoiceOriginalImage => 'Image of the original invoice';

  @override
  String get invoiceOriginalLoading => 'Loading the invoice…';

  @override
  String invoiceOriginalLoadFailed(String reason) {
    return 'The original invoice couldn\'t be loaded. $reason';
  }

  @override
  String get invoiceOriginalMissing =>
      'The original invoice is no longer available.';

  @override
  String get invoiceOriginalStorageUnavailable =>
      'The original invoice can\'t be shown in this version of the app because secure file storage isn\'t set up.';

  @override
  String get invoiceViewerZoomHint => 'Pinch to zoom and drag to move.';

  @override
  String get assistantTitle => 'AI assistant';

  @override
  String get assistantDisclaimer =>
      'Answers are generated by AI (Google Gemini) and are general guidance only, not a professional diagnosis. Only your question is sent and, if you choose a vehicle, its details and records, without the licence plate. The conversation isn\'t saved.';

  @override
  String get assistantVehicleLabel => 'Vehicle for context (optional)';

  @override
  String get assistantNoVehicle => 'No vehicle – general question';

  @override
  String get assistantLoadingRecords => 'Loading the vehicle\'s records…';

  @override
  String assistantRecordsFailed(String reason) {
    return 'The vehicle\'s records couldn\'t be loaded. $reason';
  }

  @override
  String get assistantNoMaintenance =>
      'This vehicle has no maintenance records yet, so answers will be general.';

  @override
  String get assistantAnalyze => 'Analyse history';

  @override
  String get assistantAnalyzeHint =>
      'Choose a vehicle to analyse its maintenance and cost history.';

  @override
  String get assistantEmpty =>
      'Ask anything about your car, for example: \"How often should I change the oil?\"';

  @override
  String get assistantQuestionLabel => 'Your question';

  @override
  String get assistantSend => 'Send';

  @override
  String get assistantThinking => 'Preparing an answer…';

  @override
  String assistantFailed(String reason) {
    return 'No answer was received. $reason';
  }

  @override
  String get assistantGuidanceTag =>
      'AI guidance · not a professional diagnosis';

  @override
  String get assistantSafetyNotice =>
      'This may concern a safety or mechanical fault. This isn\'t a professional diagnosis – have the vehicle checked by a qualified mechanic.';

  @override
  String get assistantGeneralAnswerNote =>
      'There are no maintenance records for this vehicle, so this is a general answer.';

  @override
  String get assistantBasisGeneral =>
      'Based on: general knowledge, no vehicle data';

  @override
  String assistantMaintenanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count maintenance records',
      one: '1 maintenance record',
      zero: 'no maintenance records',
    );
    return '$_temp0';
  }

  @override
  String assistantCostCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count other costs',
      one: '1 other cost',
      zero: 'no other costs',
    );
    return '$_temp0';
  }

  @override
  String assistantBasisVehicle(
    String vehicle,
    String maintenance,
    String costs,
  ) {
    return 'Based on: $vehicle · $maintenance · $costs';
  }

  @override
  String assistantBasisPeriod(String from, String to) {
    return '($from – $to)';
  }

  @override
  String assistantAnalysisRequest(String vehicle) {
    return 'History analysis: $vehicle';
  }

  @override
  String get assistantAnalysisTitle => 'History analysis';

  @override
  String get assistantRepeats => 'Repeats';

  @override
  String get assistantUnusualCosts => 'Unusual costs';

  @override
  String get assistantObservations => 'Observations';

  @override
  String get assistantSuggestions => 'Suggestions (guidance only)';

  @override
  String get assistantNothingFound =>
      'No repeats or unusual costs were found in the available data.';

  @override
  String assistantLimited(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'There are only $count records, so the analysis is limited and not a firm conclusion.',
      one: 'There\'s only 1 record, so the analysis is limited and not a firm conclusion.',
    );
    return '$_temp0';
  }

  @override
  String get assistantNotEnoughData =>
      'There isn\'t enough data for an analysis. Add maintenance records or expenses for this vehicle and try again.';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remindersTabUpcoming => 'Upcoming';

  @override
  String get remindersTabOverdue => 'Overdue';

  @override
  String get remindersTabCompleted => 'Completed';

  @override
  String remindersTabWithCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get remindersEmptyUpcomingTitle => 'No upcoming reminders';

  @override
  String get remindersEmptyUpcomingBody =>
      'Reminders are created from the vehicle\'s insurance and licence expiry dates, and after you log a periodic service.';

  @override
  String get remindersEmptyOverdueTitle => 'Nothing overdue';

  @override
  String get remindersEmptyOverdueBody =>
      'Reminders whose date has passed without being marked as done appear here.';

  @override
  String get remindersEmptyCompletedTitle => 'No completed reminders';

  @override
  String get remindersEmptyCompletedBody =>
      'Reminders you mark as done appear here.';

  @override
  String get remindersNoVehicle =>
      'There\'s no active vehicle. Reminders are shown for active vehicles only.';

  @override
  String get reminderTypeInsurance => 'Insurance renewal';

  @override
  String get reminderTypeLicense => 'Vehicle licence renewal';

  @override
  String get reminderTypeNextService => 'Next periodic service';

  @override
  String get reminderStateUpcoming => 'Upcoming';

  @override
  String get reminderStateOverdue => 'Overdue';

  @override
  String get reminderStateCompleted => 'Done';

  @override
  String get reminderStateDisabled => 'Off';

  @override
  String reminderDueOn(String date) {
    return 'Due $date';
  }

  @override
  String reminderDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count days',
      one: 'Tomorrow',
      zero: 'Today',
    );
    return '$_temp0';
  }

  @override
  String reminderDaysOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String get reminderDetailsTitle => 'Reminder';

  @override
  String get reminderVehicleLabel => 'Vehicle';

  @override
  String get reminderDueLabel => 'Due date';

  @override
  String get reminderStatusLabel => 'Status';

  @override
  String get reminderNotificationsLabel => 'Notifications';

  @override
  String get reminderNotificationsSchedule =>
      'The day before and on the day, at 09:00';

  @override
  String get reminderNotificationsNone => 'No notifications are sent';

  @override
  String get reminderOverdueNote =>
      'The date has passed and the reminder isn\'t marked as done. No more notifications will be sent.';

  @override
  String get reminderDisabledNote =>
      'This reminder is off, so no notifications are sent for it.';

  @override
  String get reminderFromVehicleNote =>
      'This date comes from the vehicle details. To change it, edit the vehicle.';

  @override
  String get reminderMarkDone => 'Mark as done';

  @override
  String get reminderMarkDoneTitle => 'Mark this reminder as done?';

  @override
  String get reminderMarkDoneBody =>
      'Notifications for this date will stop. After you renew, update the new expiry date in the vehicle details and a new reminder will be created.';

  @override
  String get reminderTurnOff => 'Turn off reminder';

  @override
  String get reminderTurnOn => 'Turn on reminder';

  @override
  String get reminderCompleted => 'Reminder marked as done';

  @override
  String get reminderTurnedOff =>
      'Reminder turned off. No notifications will be sent for it.';

  @override
  String get reminderTurnedOn => 'Reminder turned on';

  @override
  String reminderActionFailed(String reason) {
    return 'The change wasn\'t saved. $reason';
  }

  @override
  String get reminderNotFound =>
      'This reminder no longer exists. Its date may have been removed from the vehicle details.';

  @override
  String get reminderUnavailable =>
      'This reminder isn\'t available. The vehicle may have been archived or deleted.';

  @override
  String get reminderLinkedRecordLabel => 'Service record';

  @override
  String get reminderOpenRecord => 'View service record';

  @override
  String get reminderRecordDeleted =>
      'The service record saved when it was completed has been deleted.';

  @override
  String get reminderCompleteServiceTitle => 'Complete service';

  @override
  String get reminderCompleteServiceNote =>
      'The service details are saved in the maintenance log and the reminder is marked as done.';

  @override
  String get reminderServiceCompleted =>
      'Service saved and reminder marked as done';

  @override
  String get notificationsOffBanner =>
      'Notifications are off. Your reminders are shown here in the app, but notifications outside the app may not arrive.';

  @override
  String get notificationsAskBanner =>
      'You can get a notification the day before and on the due date, at 09:00.';

  @override
  String get notificationsAllow => 'Allow notifications';

  @override
  String get notificationsOpenSettings => 'Open notification settings';

  @override
  String get notificationsPromptTitle => 'Get reminder notifications?';

  @override
  String get notificationsPromptBody =>
      'CarCare will notify you the day before and on the due date, at 09:00. You can change this anytime in the device settings. Without notifications, reminders are still shown in the app.';

  @override
  String get notificationsPromptAllow => 'Continue';

  @override
  String get notificationsPromptLater => 'Not now';

  @override
  String get notificationsDeniedSaved =>
      'Reminder saved. Notifications are off, so the notification may not arrive; the reminder is shown in the app.';

  @override
  String get dashboardRemindersEmpty =>
      'No upcoming reminders for this vehicle.';

  @override
  String get notificationChannelName => 'Reminders';

  @override
  String get notificationChannelDescription =>
      'Insurance, licence and service reminders';

  @override
  String get notificationInsuranceTomorrow => 'Insurance expires tomorrow';

  @override
  String get notificationInsuranceToday => 'Insurance expires today';

  @override
  String get notificationLicenseTomorrow => 'Vehicle licence expires tomorrow';

  @override
  String get notificationLicenseToday => 'Vehicle licence expires today';

  @override
  String get notificationServiceTomorrow => 'Periodic service due tomorrow';

  @override
  String get notificationServiceToday => 'Periodic service due today';

  @override
  String notificationBody(String vehicle) {
    return '$vehicle · Tap to open the reminder';
  }

  @override
  String notificationTestTitle(int number) {
    return 'Test notification $number';
  }

  @override
  String notificationTestBody(String time) {
    return 'Scheduled for $time';
  }

  @override
  String get remindersDebugNotifyNow => 'Test: notify now';

  @override
  String get remindersDebugSchedule => 'Test: 10 notifications, one a minute';

  @override
  String remindersDebugScheduled(String time) {
    return '10 test notifications scheduled, the first at $time';
  }

  @override
  String get remindersMoreActions => 'More actions';

  @override
  String get remindersDebugScheduleNineAm =>
      'Test: 10 notifications tomorrow, 09:00–09:09';

  @override
  String get exactAlarmsPromptTitle => 'Get reminders exactly at 09:00?';

  @override
  String get exactAlarmsPromptBody =>
      'For reminder notifications to arrive on time, allow CarCare to set alarms and reminders. On the next screen, turn the permission on and return to the app. Without it, Android may show reminders up to an hour late.';

  @override
  String get exactAlarmsPromptAllow => 'Open settings';

  @override
  String get exactAlarmsBanner =>
      'Reminders may arrive up to an hour late. To get them exactly at 09:00, allow alarms and reminders.';

  @override
  String get exactAlarmsAllow => 'Allow exact timing';

  @override
  String get remindersDebugTapTest =>
      'Test: notification that opens a reminder, in a minute';

  @override
  String get remindersDebugClear => 'Test: remove test notifications';

  @override
  String get accountSettingsTitle => 'Account settings';

  @override
  String get accountProfileSection => 'Profile';

  @override
  String get accountEmailLabel => 'Email';

  @override
  String get accountDisplayNameLabel => 'Display name';

  @override
  String get accountDisplayNameHint => 'How the app addresses you';

  @override
  String get accountDisplayNameTooLong => 'Use up to 50 characters';

  @override
  String get accountDisplayNameSave => 'Save name';

  @override
  String get accountDisplayNameSaved => 'Name saved';

  @override
  String get accountDisplayNameSaveFailed =>
      'The name was not saved. Check the connection and try again.';

  @override
  String get accountPreferencesSection => 'Preferences';

  @override
  String get accountLanguageLabel => 'Language';

  @override
  String get accountNotificationsLabel => 'Notifications';

  @override
  String get accountNotificationsGranted => 'Allowed';

  @override
  String get accountNotificationsNotRequested => 'Not requested yet';

  @override
  String get accountNotificationsDenied =>
      'Blocked: reminders appear only in the app';

  @override
  String get accountNotificationsUnavailable => 'Not available on this device';

  @override
  String get accountNotificationsOpenSettings => 'Open settings';

  @override
  String get accountDangerSection => 'Delete account';

  @override
  String get accountDeleteButton => 'Delete account';

  @override
  String get accountDeleteTitle => 'Delete your account permanently?';

  @override
  String get accountDeleteBody =>
      'Your account and all its data will be deleted immediately and permanently: every vehicle (active and archived) with its maintenance records, refuels, charging, expenses, reminders, invoices, images and files, and your settings. This cannot be undone. Backups are deleted according to the cloud provider\'s policy.\n\nEnter your password to confirm.';

  @override
  String get accountDeletePasswordLabel => 'Password';

  @override
  String get accountDeleteConfirm => 'Delete permanently';

  @override
  String get accountDeleteCancel => 'Cancel';

  @override
  String get accountDeleteWrongPassword =>
      'Wrong password. Nothing was deleted.';

  @override
  String get accountDeleteNetwork =>
      'No connection. The account was not deleted, but some data may already be deleted. Check the connection and try again.';

  @override
  String get accountDeleteFailed =>
      'The account could not be deleted. Some data may already be deleted. Try again later.';

  @override
  String get accountDeleted => 'Your account and all its data were deleted.';

  @override
  String kwhPer100KmValue(String value) {
    return '$value kWh/100 km';
  }

  @override
  String costPer100KmValue(String value) {
    return '$value per 100 km';
  }

  @override
  String tariffValue(String value) {
    return '$value per kWh';
  }

  @override
  String get dataErrorVehicleType =>
      'This record doesn\'t fit the vehicle\'s type. The type may have been changed on another device.';

  @override
  String get chargingLogTitle => 'Charging log';

  @override
  String get fuelAndChargingLogTitle => 'Fuel & charging log';

  @override
  String get chargingAdd => 'Add charging';

  @override
  String get chargingFormEditTitle => 'Edit charging';

  @override
  String get recordTimeLabel => 'Time';

  @override
  String get chargingEnergyLabel => 'Energy charged (kWh)';

  @override
  String get chargingLocationLabel => 'Charging location';

  @override
  String get chargingLocationHome => 'Home';

  @override
  String get chargingLocationPublic => 'Public station';

  @override
  String get chargingLocationOther => 'Other';

  @override
  String get chargingOdometerLabel => 'Odometer at charging (km)';

  @override
  String get chargingBatteryBeforeLabel => 'Battery before charging (%)';

  @override
  String get chargingBatteryAfterLabel => 'Battery after charging (%)';

  @override
  String get chargingAmountHint => 'Enter 0 for free charging';

  @override
  String get recordTimeInFuture => 'The time can\'t be in the future';

  @override
  String get chargingEnergyRequired => 'Enter the energy charged';

  @override
  String get chargingEnergyInvalid => 'Enter a number such as 40 or 40.5';

  @override
  String get chargingEnergyNotPositive => 'Energy must be more than 0';

  @override
  String get chargingEnergyTooLarge => 'Enter up to 1,000 kWh';

  @override
  String get chargingLocationRequired => 'Choose where you charged';

  @override
  String get chargingAmountRequired =>
      'Enter the amount paid, or 0 for free charging';

  @override
  String get chargingAmountNegative => 'The amount can\'t be negative';

  @override
  String get chargingBatteryRequired => 'Enter the battery level';

  @override
  String get chargingBatteryInvalid => 'Enter a whole number from 0 to 100';

  @override
  String get chargingBatteryNotHigher => 'Must be higher than before charging';

  @override
  String get chargingCostTitle => 'Charging cost';

  @override
  String get chargingCostPending =>
      'The cost is calculated once you enter the energy.';

  @override
  String chargingCostFormula(String energy, String tariff) {
    return '$energy × $tariff';
  }

  @override
  String get chargingRecordTariffNote =>
      'Uses the tariff saved with this charging.';

  @override
  String get chargingNoTariff =>
      'No home electricity tariff is set. Set it once to have home charging costs calculated, or enter the amount for this charging.';

  @override
  String get chargingTariffNeeded => 'Set a tariff or enter the amount';

  @override
  String get chargingTariffLoading => 'Loading the electricity tariff';

  @override
  String get chargingTariffLoadFailed =>
      'Couldn\'t load your home electricity tariff. Try again or enter the amount.';

  @override
  String get chargingSetTariff => 'Set tariff';

  @override
  String get chargingEnterAmount => 'Enter amount';

  @override
  String get chargingSaved => 'Charging saved';

  @override
  String get chargingDeleted => 'Charging deleted';

  @override
  String get chargingDeleteTitle => 'Delete this charging?';

  @override
  String energyDeleteBody(String kind, String effect) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'refuel': 'The refuel',
      'other': 'The charging',
    });
    String _temp1 = intl.Intl.selectLogic(effect, {
      'consumption': 'Consumption and the expense summary',
      'cost': 'The cost per 100 km and the expense summary',
      'other': 'The expense summary',
    });
    return '$_temp0 will be deleted permanently. $_temp1 will be recalculated.';
  }

  @override
  String get energyDecreaseTitle => 'Lower than the previous record';

  @override
  String energyDecreaseBody(
    String odometer,
    String previousKind,
    String previous,
    String date,
    String effect,
  ) {
    String _temp0 = intl.Intl.selectLogic(previousKind, {
      'refuel': 'refuel',
      'other': 'charging',
    });
    String _temp1 = intl.Intl.selectLogic(effect, {
      'consumption': 'A record confirmed this way won\'t be used to calculate consumption.',
      'cost': 'If you confirm it, the cost per 100 km is calculated from this record on.',
      'other': '',
    });
    return 'The odometer you entered ($odometer) is lower than at the previous $_temp0 ($previous on $date). Correct it, or confirm that it is right. $_temp1';
  }

  @override
  String get chargingHistoryTitle => 'Charging';

  @override
  String get chargingEmptyTitle => 'No charging yet';

  @override
  String get chargingEmptyBody =>
      'Record each charge to track electricity consumption and costs.';

  @override
  String get chargingEmptyArchivedBody =>
      'No charging was recorded for this vehicle.';

  @override
  String get energyEmptyBody =>
      'Record each refuel and charge to see the energy cost per 100 km.';

  @override
  String chargingBatteryRange(String before, String after) {
    return 'Battery $before% to $after%';
  }

  @override
  String get electricConsumptionTitle => 'Electricity consumption';

  @override
  String get electricNotEnoughDataBody =>
      'Consumption is calculated between two consecutive charges, from the battery level and the odometer.';

  @override
  String get electricNoCapacityTitle => 'Battery capacity is missing';

  @override
  String get electricNoCapacityBody =>
      'To calculate electricity consumption, add the battery capacity to the vehicle\'s details.';

  @override
  String get electricAddCapacity => 'Add battery capacity';

  @override
  String get energyCostTitle => 'Energy cost';

  @override
  String get energyCostEstimate => 'Estimate';

  @override
  String get energyCostNote =>
      'Calculated from refuels and charges together. A plug-in hybrid\'s fuel and electricity consumption can\'t be calculated separately.';

  @override
  String get energyCostNotEnoughBody =>
      'The cost per 100 km is calculated from at least two refuels or charges at different odometer readings.';

  @override
  String get energyRangeStart =>
      'Cost calculation starts here: odometer lower than before';

  @override
  String get expenseCategoryCharging => 'Charging';

  @override
  String get expensesSourceCharging => 'Charging log';

  @override
  String get expenseAutoChargingNote =>
      'Charging from the Charging log is added to the summary automatically. Use this form only for charging costs that aren\'t recorded there, so nothing is counted twice.';

  @override
  String get fuelFullTankHintPlugIn => 'Turn off for a partial refuel.';

  @override
  String get homeTariffLabel => 'Home electricity tariff';

  @override
  String get homeTariffNotSet =>
      'Not set. Used to calculate the cost of home charging.';

  @override
  String get homeTariffLoadFailed =>
      'Couldn\'t load the tariff. Tap to try again.';

  @override
  String get homeTariffFieldLabel => 'Price per kWh (₪)';

  @override
  String get homeTariffHint =>
      'As shown on your electricity bill. Charging already recorded keeps its cost.';

  @override
  String get homeTariffRequired => 'Enter the price per kWh';

  @override
  String get homeTariffInvalid => 'Enter a price such as 0.64';

  @override
  String get homeTariffTooManyDecimals =>
      'Use at most 4 digits after the decimal point';

  @override
  String get homeTariffNotPositive => 'The price must be more than 0';

  @override
  String get homeTariffTooLarge => 'Enter a price up to ₪10';

  @override
  String get homeTariffRemove => 'Remove tariff';

  @override
  String get homeTariffSaved => 'Tariff saved';

  @override
  String get homeTariffRemoved => 'Tariff removed';

  @override
  String homeTariffSaveFailed(String reason) {
    return 'The tariff wasn\'t saved. $reason';
  }

  @override
  String get assistantBasisCharging => 'charging summary';

  @override
  String get navHome => 'Home';

  @override
  String get navMyCar => 'My car';

  @override
  String get navAdd => 'Add a record';

  @override
  String get navServices => 'Services';

  @override
  String get navAccount => 'My account';

  @override
  String get vehicleSwitcherTitle => 'Choose a vehicle';

  @override
  String vehicleSwitcherLabel(String name) {
    return 'Selected vehicle: $name. Change vehicle';
  }

  @override
  String addRecordFor(String name) {
    return 'Add a record for $name';
  }

  @override
  String get addRecordNoVehicle => 'To add a record, add a vehicle first.';

  @override
  String get dashboardRefuelled => 'I refuelled';

  @override
  String get dashboardCharged => 'I charged';

  @override
  String get serviceUnavailable =>
      'This service isn\'t available in this version. The rest of the app works as usual.';

  @override
  String get accountAppearanceLabel => 'Appearance';

  @override
  String get finderTitle => 'Garages and test centres';

  @override
  String get finderKindGarages => 'Garages';

  @override
  String get finderKindTestCentres => 'Test centres';

  @override
  String get finderKindGarage => 'Authorised garage';

  @override
  String get finderKindTestCentre => 'Vehicle test centre';

  @override
  String get finderNearMe => 'Near me';

  @override
  String finderPlaceLabel(String place) {
    return 'Search area: $place. Change';
  }

  @override
  String get finderChooseTown => 'Choose a town';

  @override
  String get finderOtherTown => 'Choose another town';

  @override
  String get finderTownSearch => 'Search for a town';

  @override
  String get finderTownNone =>
      'No town with this name was found. Town names are in Hebrew.';

  @override
  String get finderFilterLabel => 'Filter by repair type';

  @override
  String get finderGroupMechanics => 'Mechanics';

  @override
  String get finderGroupElectrics => 'Car electrics';

  @override
  String get finderGroupBody => 'Body and paint';

  @override
  String get finderGroupTyres => 'Tyres';

  @override
  String get finderGroupSuspension => 'Suspension and brakes';

  @override
  String get finderGroupAirConditioning => 'Air conditioning';

  @override
  String get finderGroupHybrid => 'Hybrid and electric';

  @override
  String get finderGroupChecks => 'Vehicle checks';

  @override
  String finderDistance(String km) {
    return 'About $km km, to the town centre';
  }

  @override
  String get finderDistanceUnderOne => 'Less than 1 km, to the town centre';

  @override
  String finderSource(String date) {
    return 'Source: Israel Ministry of Transport and Road Safety, data.gov.il. Data as of $date. Town centres: © OpenStreetMap contributors.';
  }

  @override
  String get finderLoading => 'Loading garages';

  @override
  String get finderLoadFailed => 'The list of garages couldn\'t be read.';

  @override
  String get finderLocationWhy =>
      'To show the garages nearest to you, CarCare needs your device\'s approximate location. It is used only on the device to work out the distance, and is not saved or sent.';

  @override
  String get finderLocationAllow => 'Share location';

  @override
  String get finderLocationDenied =>
      'Location isn\'t allowed. It is needed only to show the garages nearest to you. Choose a town from the list, or allow the location in the settings.';

  @override
  String get finderLocationOff =>
      'Location is turned off on this device. It is needed only to show the garages nearest to you. Choose a town from the list, or turn the location on in the settings.';

  @override
  String get finderOpenSettings => 'Open settings';

  @override
  String get finderLocationTimeout =>
      'We couldn\'t find your location. Try again or choose a town.';

  @override
  String get finderEmptyTitle => 'No results';

  @override
  String finderEmptyFiltered(String town) {
    return 'No garage in $town is authorised for the chosen repair types.';
  }

  @override
  String finderEmptyGarages(String town) {
    return 'The list has no garage in $town.';
  }

  @override
  String finderEmptyTestCentres(String town) {
    return 'The list has no test centre in $town.';
  }

  @override
  String get finderClearFilter => 'Clear filter';

  @override
  String get finderAddress => 'Address';

  @override
  String get finderPhone => 'Phone';

  @override
  String get finderNoPhone => 'No phone number';

  @override
  String get finderServices => 'Authorised repair types';

  @override
  String get finderCallFirst =>
      'Opening hours and ratings aren\'t in the data. We recommend calling before you go.';

  @override
  String get finderDial => 'Call';

  @override
  String get finderNavigate => 'Navigate';

  @override
  String get finderNavigateWith => 'Navigate with';

  @override
  String get finderOpenMaps => 'Show in Google Maps';

  @override
  String get finderOffline =>
      'An internet connection is needed to open navigation or maps.';

  @override
  String get finderOpenFailed =>
      'The app couldn\'t be opened. The address and phone are on the screen.';

  @override
  String get parkingParkedHere => 'Parked here';

  @override
  String get parkingLocating => 'Finding your location…';

  @override
  String get parkingSaving => 'Saving your parking…';

  @override
  String get parkingLoading => 'Loading your parking…';

  @override
  String get parkingSaved => 'Parking saved';

  @override
  String get parkingSavedLate =>
      'Your last parking change was saved after all.';

  @override
  String parkingSaveFailed(String reason) {
    return 'The parking wasn\'t saved. $reason';
  }

  @override
  String parkingLoadFailed(String reason) {
    return 'Your parking can\'t be shown. $reason';
  }

  @override
  String get parkingCardTitle => 'Car parked';

  @override
  String get parkingCardOpen => 'Open parking details';

  @override
  String parkingTimeLeft(String time) {
    return '$time left';
  }

  @override
  String parkingEndsAt(String time) {
    return 'Until $time';
  }

  @override
  String parkingDurationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String parkingDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get parkingTimeEnded => 'Parking time has ended';

  @override
  String get parkingSheetTitle => 'Save where you parked';

  @override
  String get parkingLocationWhy =>
      'To save where you parked, CarCare needs your device\'s location while you use the app. The spot is saved in your account. Showing the map sends the area shown to the map provider, and walking directions send the car\'s location to Google Maps.';

  @override
  String get parkingLocationAllow => 'Share location';

  @override
  String get parkingLocationDenied =>
      'Location isn\'t allowed. You can allow it in the settings, or save a note only.';

  @override
  String get parkingLocationOff =>
      'Location is turned off on this device. You can turn it on in the settings, or save a note only.';

  @override
  String get parkingLocationTimeout =>
      'We couldn\'t find your location within 15 seconds. Try again, or save a note only.';

  @override
  String get parkingLocationFound => 'Your location was found.';

  @override
  String get parkingSaveLocation => 'Save this location';

  @override
  String get parkingOpenSettings => 'Open settings';

  @override
  String get parkingNoteOnlyTitle => 'Or save a note only';

  @override
  String get parkingNoteLabel => 'Note';

  @override
  String get parkingNoteHint => 'For example: level -2, pillar B14';

  @override
  String get parkingNoteRequired =>
      'Write a note to save your parking without a location.';

  @override
  String get parkingNoteTooLong => 'The note can be up to 100 characters.';

  @override
  String get parkingSaveNoteOnly => 'Save note only';

  @override
  String get parkingDetailsTitle => 'Where I parked';

  @override
  String get parkingMapLabel => 'Map of the area around your car';

  @override
  String get parkingMapCredit => '© OpenStreetMap contributors';

  @override
  String get parkingMarkerCar => 'Your car';

  @override
  String get parkingMarkerYou => 'Your location';

  @override
  String get parkingLegendCar => 'Parked car';

  @override
  String get parkingApproximate =>
      'The location is approximate. Consider adding a note.';

  @override
  String parkingDistance(String distance) {
    return '$distance from you in a straight line';
  }

  @override
  String parkingMeters(String meters) {
    return '$meters m';
  }

  @override
  String parkingKilometers(String km) {
    return '$km km';
  }

  @override
  String get parkingYouExplain =>
      'To show where you are and the distance to your car, share your location.';

  @override
  String get parkingYouDenied =>
      'Location isn\'t allowed, so your location and the distance aren\'t shown. You can allow it in the settings.';

  @override
  String get parkingYouOff =>
      'Location is turned off on this device, so your location and the distance aren\'t shown.';

  @override
  String get parkingYouTimeout =>
      'We couldn\'t find your location, so the distance isn\'t shown.';

  @override
  String parkingSavedAt(String time) {
    return 'Saved $time';
  }

  @override
  String get parkingDetailsSection => 'Parking details';

  @override
  String get parkingEndTimeLabel => 'End time';

  @override
  String get parkingEndTimeNone => 'Not set';

  @override
  String get parkingSetEndTime => 'Set end time';

  @override
  String get parkingEndDate => 'Date';

  @override
  String get parkingEndHour => 'Time';

  @override
  String get parkingRemoveEndTime => 'Remove end time';

  @override
  String get parkingEndTimeInPast =>
      'That time has passed. Choose a later time.';

  @override
  String get parkingReminderLabel => 'Reminder before the end';

  @override
  String get parkingReminderNone => 'None';

  @override
  String parkingReminderOption(int minutes) {
    return '$minutes min before';
  }

  @override
  String get parkingReminderPassedHint =>
      'Reminders whose time has already passed aren\'t available.';

  @override
  String get parkingReminderPassed =>
      'That reminder\'s time has passed. Choose a shorter one or none.';

  @override
  String get parkingEditDetails => 'Edit parking details';

  @override
  String get parkingReminderTime => 'Reminder';

  @override
  String get parkingSaveChanges => 'Save changes';

  @override
  String get parkingChangesSaved => 'Changes saved';

  @override
  String parkingChangesFailed(String reason) {
    return 'The changes weren\'t saved. $reason';
  }

  @override
  String get parkingReminderNotAllowed =>
      'Notifications are off, so you won\'t get a reminder. The end time was saved.';

  @override
  String get parkingReminderUnavailable =>
      'Reminders aren\'t available on this device. The end time was saved.';

  @override
  String get parkingNavigate => 'Navigate to car';

  @override
  String get parkingNavigateOffline =>
      'An internet connection is needed to open directions.';

  @override
  String get parkingNavigateFailed => 'Google Maps couldn\'t be opened.';

  @override
  String get parkingFound => 'Found my car';

  @override
  String get parkingFoundTitle => 'Found your car?';

  @override
  String get parkingFoundBody =>
      'The saved parking and its reminder will be removed.';

  @override
  String parkingFoundFailed(String reason) {
    return 'The parking wasn\'t removed. $reason';
  }

  @override
  String get parkingParkedElsewhere => 'New parking';

  @override
  String get parkingReplaceTitle => 'Replace the saved parking?';

  @override
  String get parkingReplaceBody =>
      'The current parking and its reminder will be replaced by where you are now.';

  @override
  String get parkingReplaceConfirm => 'Replace';

  @override
  String get parkingGone => 'This parking is no longer saved.';

  @override
  String get parkingNotificationTitle => 'Parking time is almost up';

  @override
  String parkingNotificationBody(int minutes) {
    return 'Your parking ends in $minutes minutes.';
  }

  @override
  String get parkingMapUnavailable =>
      'The map couldn\'t load. The car\'s position and walking directions are still available.';

  @override
  String get stationTitle => 'Fuel and charging';

  @override
  String get stationKindsLabel => 'Type of stations';

  @override
  String get stationKindFuel => 'Fuel';

  @override
  String get stationKindCharging => 'Charging';

  @override
  String get stationFuel => 'Fuel station';

  @override
  String get stationCharging => 'Charging site';

  @override
  String get stationCompanyAll => 'Company: all';

  @override
  String stationCompanyOne(String name) {
    return 'Company: $name';
  }

  @override
  String stationCompanyCount(int count) {
    return 'Companies: $count';
  }

  @override
  String get stationCompanyTitle => 'Filter by company';

  @override
  String get stationCompanyApply => 'Show stations';

  @override
  String get stationFastOnly => 'Fast charging only';

  @override
  String stationMetres(String distance) {
    return '$distance m in a straight line';
  }

  @override
  String stationKm(String distance) {
    return '$distance km in a straight line';
  }

  @override
  String stationMetresFromTown(String distance, String town) {
    return '$distance m in a straight line from the centre of $town';
  }

  @override
  String stationKmFromTown(String distance, String town) {
    return '$distance km in a straight line from the centre of $town';
  }

  @override
  String stationOperator(String name) {
    return 'Operator: $name';
  }

  @override
  String stationPoints(int fast, int slow) {
    return 'Fast points: $fast · Slow points: $slow';
  }

  @override
  String get stationAvailability =>
      'It isn\'t known whether a point is free right now.';

  @override
  String get stationMapLabel => 'Map of the stations';

  @override
  String stationCluster(int count) {
    return '$count stations close together. Zoom in';
  }

  @override
  String get stationMapOffline =>
      'The map needs an internet connection. The list is available.';

  @override
  String stationSource(String fuelDate, String chargingDate) {
    return 'Sources: fuel stations – Israel Ministry of Energy, as of $fuelDate. Charging sites – Israel Ministry of Transport and Road Safety, as of $chargingDate. data.gov.il. Town centres: © OpenStreetMap contributors.';
  }

  @override
  String get stationLoading => 'Loading stations';

  @override
  String get stationLoadFailed => 'The list of stations couldn\'t be read.';

  @override
  String get stationLocationWhy =>
      'To show the stations nearest to you, CarCare needs your device\'s location. It is used only on the device to work out the distance, and is not saved or sent to CarCare\'s servers. To draw the map, the area it shows is sent to the map provider, OpenStreetMap.';

  @override
  String get stationLocationDenied =>
      'Location isn\'t allowed. It is needed only to show the stations nearest to you. Choose a town from the list, or allow the location in the settings.';

  @override
  String get stationLocationOff =>
      'Location is turned off on this device. It is needed only to show the stations nearest to you. Choose a town from the list, or turn the location on in the settings.';

  @override
  String get stationEmpty => 'No station matches the filter.';

  @override
  String get stationOpenFailed =>
      'The app couldn\'t be opened. The station\'s details are on the screen.';

  @override
  String stationMetresShort(String distance) {
    return '$distance m';
  }

  @override
  String stationKmShort(String distance) {
    return '$distance km';
  }

  @override
  String get stationFastPoints => 'Fast points';

  @override
  String get stationSlowPoints => 'Slow points';

  @override
  String stationCountFuel(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString fuel stations',
      one: '1 fuel station',
    );
    return '$_temp0';
  }

  @override
  String stationCountCharging(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString charging sites',
      one: '1 charging site',
    );
    return '$_temp0';
  }

  @override
  String stationCountBoth(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString stations and charging sites',
      one: '1 station',
    );
    return '$_temp0';
  }

  @override
  String stationNearest(String distance) {
    return 'Nearest: $distance';
  }

  @override
  String get stationListExpand => 'Show more of the list';

  @override
  String get stationListCollapse => 'Show the map';

  @override
  String get stationRecenter => 'Back to my location';

  @override
  String stationRecenterTown(String town) {
    return 'Back to the centre of $town';
  }

  @override
  String get stationSourcesTitle => 'Data sources';
}

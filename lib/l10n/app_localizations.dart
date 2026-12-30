import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_he.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('he'),
  ];

  /// Product name. Not translated.
  ///
  /// In he, this message translates to:
  /// **'CarCare'**
  String get appTitle;

  /// Email field label.
  ///
  /// In he, this message translates to:
  /// **'דוא״ל'**
  String get authEmailLabel;

  /// Password field label.
  ///
  /// In he, this message translates to:
  /// **'סיסמה'**
  String get authPasswordLabel;

  /// Tooltip / screen-reader label for the show-password button.
  ///
  /// In he, this message translates to:
  /// **'הצגת הסיסמה'**
  String get authShowPassword;

  /// Tooltip / screen-reader label for the hide-password button.
  ///
  /// In he, this message translates to:
  /// **'הסתרת הסיסמה'**
  String get authHidePassword;

  /// Opens the password-reset flow (FR-003).
  ///
  /// In he, this message translates to:
  /// **'שכחת סיסמה?'**
  String get authForgotPasswordLink;

  /// Primary button in sign-in mode.
  ///
  /// In he, this message translates to:
  /// **'כניסה'**
  String get authSignInButton;

  /// Primary button in register mode.
  ///
  /// In he, this message translates to:
  /// **'יצירת חשבון'**
  String get authRegisterButton;

  /// Text before the switch-to-register link.
  ///
  /// In he, this message translates to:
  /// **'אין לך חשבון?'**
  String get authNoAccountPrompt;

  /// Switches SCR-01 to register mode.
  ///
  /// In he, this message translates to:
  /// **'להרשמה'**
  String get authRegisterLink;

  /// Text before the switch-to-sign-in link.
  ///
  /// In he, this message translates to:
  /// **'כבר יש לך חשבון?'**
  String get authHaveAccountPrompt;

  /// Switches SCR-01 to sign-in mode.
  ///
  /// In he, this message translates to:
  /// **'לכניסה'**
  String get authSignInLink;

  /// Connectivity notice at the bottom of SCR-01 (W-01, FR-032).
  ///
  /// In he, this message translates to:
  /// **'השימוש באפליקציה דורש חיבור לאינטרנט. הנתונים נשמרים בחשבון שלך וזמינים בכל מכשיר.'**
  String get authInternetNotice;

  /// Screen-reader label for the loading indicator.
  ///
  /// In he, this message translates to:
  /// **'מתבצעת פעולה, נא להמתין'**
  String get authSubmitting;

  /// Email field is empty.
  ///
  /// In he, this message translates to:
  /// **'יש להזין כתובת דוא״ל'**
  String get validationEmailRequired;

  /// Email field has an invalid format.
  ///
  /// In he, this message translates to:
  /// **'כתובת הדוא״ל אינה תקינה'**
  String get validationEmailInvalid;

  /// Password field is empty.
  ///
  /// In he, this message translates to:
  /// **'יש להזין סיסמה'**
  String get validationPasswordRequired;

  /// Password shorter than the minimum length (D5: Firebase default).
  ///
  /// In he, this message translates to:
  /// **'הסיסמה חייבת לכלול לפחות {minLength} תווים'**
  String validationPasswordTooShort(int minLength);

  /// Generic sign-in error. Must not reveal whether the account exists (FR-002, US-01 AC-3).
  ///
  /// In he, this message translates to:
  /// **'הדוא״ל או הסיסמה שגויים. נא לנסות שוב.'**
  String get errorInvalidCredentials;

  /// Registration with a taken email (FR-001, US-01 AC-2).
  ///
  /// In he, this message translates to:
  /// **'כבר קיים חשבון עם כתובת דוא״ל זו. אפשר להיכנס או לאפס סיסמה.'**
  String get errorEmailAlreadyInUse;

  /// Server rejected the password (FR-001, US-01 AC-2).
  ///
  /// In he, this message translates to:
  /// **'הסיסמה אינה עומדת בדרישות. נא לבחור סיסמה אחרת.'**
  String get errorWeakPassword;

  /// Network failure (FR-032, US-01 AC-6).
  ///
  /// In he, this message translates to:
  /// **'אין חיבור לאינטרנט. נא לבדוק את החיבור ולנסות שוב.'**
  String get errorNetwork;

  /// Rate-limited by the authentication service.
  ///
  /// In he, this message translates to:
  /// **'בוצעו יותר מדי ניסיונות. נא לנסות שוב מאוחר יותר.'**
  String get errorTooManyRequests;

  /// Any other failure. Never shows internal details (NFR-12).
  ///
  /// In he, this message translates to:
  /// **'משהו השתבש. נא לנסות שוב.'**
  String get errorUnknown;

  /// Password-reset dialog title (FR-003).
  ///
  /// In he, this message translates to:
  /// **'איפוס סיסמה'**
  String get resetTitle;

  /// Password-reset dialog explanation.
  ///
  /// In he, this message translates to:
  /// **'יש להזין את כתובת הדוא״ל של החשבון, ונשלח אליה קישור לאיפוס הסיסמה.'**
  String get resetDescription;

  /// Sends the password-reset email.
  ///
  /// In he, this message translates to:
  /// **'שליחת קישור לאיפוס'**
  String get resetSendButton;

  /// Neutral confirmation (FR-003, US-01 AC-4). Must not reveal whether the account exists.
  ///
  /// In he, this message translates to:
  /// **'אם קיים חשבון עם כתובת זו, נשלח אליה קישור לאיפוס הסיסמה. אם הקישור פג תוקף, אפשר לבקש קישור חדש דרך ״שכחת סיסמה?״ במסך הכניסה.'**
  String get resetConfirmation;

  /// Reset screen hero title after the request was sent. Must not imply that the account exists.
  ///
  /// In he, this message translates to:
  /// **'כדאי לבדוק את הדוא״ל'**
  String get resetSentTitle;

  /// Reset screen hero subtitle after the request was sent (replaces resetDescription).
  ///
  /// In he, this message translates to:
  /// **'יש לפתוח את הקישור שבהודעה כדי לבחור סיסמה חדשה. ייתכן שההודעה תגיע תוך כמה דקות, ולכן כדאי לבדוק גם בתיקיית הספאם.'**
  String get resetSentDescription;

  /// SCR-02 empty state heading when the user has no vehicle (GAR-AC-01).
  ///
  /// In he, this message translates to:
  /// **'עדיין אין רכבים'**
  String get dashboardEmptyTitle;

  /// SCR-02 empty state text (US-01 AC-1).
  ///
  /// In he, this message translates to:
  /// **'כאן יוצגו פרטי הרכב שלך. כדי להתחיל, יש להוסיף רכב.'**
  String get dashboardEmptyBody;

  /// Opens SCR-04 to add a vehicle (GAR-FR-04, GAR-AC-01).
  ///
  /// In he, this message translates to:
  /// **'הוספת רכב'**
  String get dashboardAddVehicle;

  /// SCR-01 hero title in sign-in mode.
  ///
  /// In he, this message translates to:
  /// **'ברוכים השבים'**
  String get authSignInTitle;

  /// SCR-01 hero subtitle in sign-in mode.
  ///
  /// In he, this message translates to:
  /// **'כניסה לחשבון CarCare שלך'**
  String get authSignInSubtitle;

  /// SCR-01 hero title in register mode.
  ///
  /// In he, this message translates to:
  /// **'יצירת חשבון'**
  String get authRegisterTitle;

  /// SCR-01 hero subtitle in register mode.
  ///
  /// In he, this message translates to:
  /// **'כל המידע על הרכב שלך, במקום אחד'**
  String get authRegisterSubtitle;

  /// Returns from the password-reset screen to SCR-01.
  ///
  /// In he, this message translates to:
  /// **'חזרה לכניסה'**
  String get resetBackToSignIn;

  /// Appearance option: follow the device setting.
  ///
  /// In he, this message translates to:
  /// **'לפי המכשיר'**
  String get appearanceSystem;

  /// Appearance option: light.
  ///
  /// In he, this message translates to:
  /// **'בהיר'**
  String get appearanceLight;

  /// Appearance option: dark.
  ///
  /// In he, this message translates to:
  /// **'כהה'**
  String get appearanceDark;

  /// Tooltip and screen-reader label of the appearance button; names the current choice.
  ///
  /// In he, this message translates to:
  /// **'מראה: {mode}'**
  String appearanceTooltip(String mode);

  /// Tooltip and screen-reader label of the language button; names the current language.
  ///
  /// In he, this message translates to:
  /// **'שפה: {language}'**
  String languageTooltip(String language);

  /// Language option; always the language's own name
  ///
  /// In he, this message translates to:
  /// **'עברית'**
  String get languageHebrew;

  /// Language option; always the language's own name
  ///
  /// In he, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Account menu item that signs out (FR-004).
  ///
  /// In he, this message translates to:
  /// **'התנתקות'**
  String get signOutMenuItem;

  /// Sign-out confirmation dialog title.
  ///
  /// In he, this message translates to:
  /// **'להתנתק מהחשבון?'**
  String get signOutDialogTitle;

  /// Sign-out confirmation text. States that nothing is deleted.
  ///
  /// In he, this message translates to:
  /// **'אפשר להיכנס שוב בכל עת עם הדוא״ל והסיסמה. החשבון והנתונים נשמרים.'**
  String get signOutDialogBody;

  /// Closes the sign-out dialog without signing out.
  ///
  /// In he, this message translates to:
  /// **'ביטול'**
  String get signOutCancel;

  /// Confirms sign-out.
  ///
  /// In he, this message translates to:
  /// **'התנתקות'**
  String get signOutConfirm;

  /// Retries a failed operation.
  ///
  /// In he, this message translates to:
  /// **'ניסיון חוזר'**
  String get commonRetry;

  /// Closes a dialog or form without changes.
  ///
  /// In he, this message translates to:
  /// **'ביטול'**
  String get commonCancel;

  /// Closes a dialog.
  ///
  /// In he, this message translates to:
  /// **'סגירה'**
  String get commonClose;

  /// App-bar action and title of SCR-03 (vehicle list).
  ///
  /// In he, this message translates to:
  /// **'הרכבים שלי'**
  String get dashboardMyVehicles;

  /// Label of the dashboard vehicle selector (GAR-FR-04).
  ///
  /// In he, this message translates to:
  /// **'רכב נבחר'**
  String get dashboardSelectedVehicle;

  /// Dashboard empty state when every vehicle is archived.
  ///
  /// In he, this message translates to:
  /// **'אין רכבים פעילים'**
  String get dashboardNoActiveTitle;

  /// Screen-reader label while vehicles load.
  ///
  /// In he, this message translates to:
  /// **'טוען את הרכבים'**
  String get garageLoading;

  /// Vehicles failed to load. {reason} is a data-failure message.
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את הרכבים. {reason}'**
  String garageLoadFailed(String reason);

  /// SCR-03 tab of active vehicles (GAR-FR-03).
  ///
  /// In he, this message translates to:
  /// **'פעילים'**
  String get garageTabActive;

  /// SCR-03 tab of archived vehicles (GAR-FR-03).
  ///
  /// In he, this message translates to:
  /// **'ארכיון'**
  String get garageTabArchived;

  /// Empty Active tab.
  ///
  /// In he, this message translates to:
  /// **'רכבים שיתווספו יופיעו כאן.'**
  String get garageEmptyActiveBody;

  /// Empty Archive tab title.
  ///
  /// In he, this message translates to:
  /// **'אין רכבים בארכיון'**
  String get garageEmptyArchivedTitle;

  /// Empty Archive tab text (GAR-FR-08).
  ///
  /// In he, this message translates to:
  /// **'רכבים שיועברו לארכיון יופיעו כאן, יחד עם ההיסטוריה שלהם.'**
  String get garageEmptyArchivedBody;

  /// Tooltip and screen-reader label of a vehicle's menu.
  ///
  /// In he, this message translates to:
  /// **'פעולות עבור {name}'**
  String vehicleMenuTooltip(String name);

  /// Vehicle action: edit (SCR-04).
  ///
  /// In he, this message translates to:
  /// **'עריכה'**
  String get vehicleActionEdit;

  /// Vehicle action: archive (GAR-FR-08).
  ///
  /// In he, this message translates to:
  /// **'העברה לארכיון'**
  String get vehicleActionArchive;

  /// Vehicle action: permanent deletion (GAR-FR-09).
  ///
  /// In he, this message translates to:
  /// **'מחיקה לצמיתות'**
  String get vehicleActionDelete;

  /// Vehicle action: manual odometer update (GAR-FR-06).
  ///
  /// In he, this message translates to:
  /// **'עדכון קילומטראז׳'**
  String get vehicleActionUpdateOdometer;

  /// Status label of an archived vehicle.
  ///
  /// In he, this message translates to:
  /// **'בארכיון'**
  String get vehicleArchivedBadge;

  /// SCR-04 title when adding.
  ///
  /// In he, this message translates to:
  /// **'הוספת רכב'**
  String get vehicleFormAddTitle;

  /// SCR-04 title when editing.
  ///
  /// In he, this message translates to:
  /// **'עריכת רכב'**
  String get vehicleFormEditTitle;

  /// SCR-04: required fields are marked in advance (GAR-FR-02).
  ///
  /// In he, this message translates to:
  /// **'שדות המסומנים ב-* הם שדות חובה.'**
  String get vehicleFormRequiredNote;

  /// SCR-04 save button.
  ///
  /// In he, this message translates to:
  /// **'שמירה'**
  String get vehicleFormSave;

  /// Screen-reader label while saving.
  ///
  /// In he, this message translates to:
  /// **'שומר, נא להמתין'**
  String get vehicleFormSaving;

  /// Vehicle make (required).
  ///
  /// In he, this message translates to:
  /// **'יצרן'**
  String get vehicleMakeLabel;

  /// Vehicle model (required).
  ///
  /// In he, this message translates to:
  /// **'דגם'**
  String get vehicleModelLabel;

  /// Year of manufacture (required).
  ///
  /// In he, this message translates to:
  /// **'שנת ייצור'**
  String get vehicleYearLabel;

  /// Licence plate (optional).
  ///
  /// In he, this message translates to:
  /// **'מספר רישוי'**
  String get vehicleLicensePlateLabel;

  /// Odometer reading in km (optional).
  ///
  /// In he, this message translates to:
  /// **'קילומטראז׳ (ק״מ)'**
  String get vehicleOdometerLabel;

  /// Insurance expiry date (optional).
  ///
  /// In he, this message translates to:
  /// **'תוקף ביטוח'**
  String get vehicleInsuranceExpiryLabel;

  /// Vehicle licence expiry date (optional).
  ///
  /// In he, this message translates to:
  /// **'תוקף רישיון רכב'**
  String get vehicleLicenseExpiryLabel;

  /// Shown for an empty optional value.
  ///
  /// In he, this message translates to:
  /// **'לא צוין'**
  String get vehicleNotSpecified;

  /// Tooltip of the button that clears a date.
  ///
  /// In he, this message translates to:
  /// **'ניקוי התאריך'**
  String get vehicleDateClear;

  /// Odometer with unit. {value} is already formatted.
  ///
  /// In he, this message translates to:
  /// **'{value} ק״מ'**
  String vehicleOdometerValue(String value);

  /// Vehicle type, a required choice (GAR-FR-13).
  ///
  /// In he, this message translates to:
  /// **'סוג רכב'**
  String get vehicleTypeLabel;

  /// Vehicle type.
  ///
  /// In he, this message translates to:
  /// **'בנזין'**
  String get vehicleTypePetrol;

  /// Vehicle type.
  ///
  /// In he, this message translates to:
  /// **'דיזל'**
  String get vehicleTypeDiesel;

  /// Vehicle type.
  ///
  /// In he, this message translates to:
  /// **'היברידי'**
  String get vehicleTypeHybrid;

  /// Vehicle type: plug-in hybrid.
  ///
  /// In he, this message translates to:
  /// **'היברידי נטען'**
  String get vehicleTypePlugInHybrid;

  /// Vehicle type.
  ///
  /// In he, this message translates to:
  /// **'חשמלי'**
  String get vehicleTypeElectric;

  /// Powertrain of a hybrid or plug-in hybrid, a required choice (GAR-FR-13).
  ///
  /// In he, this message translates to:
  /// **'שילוב הנעה'**
  String get vehiclePowertrainLabel;

  /// Powertrain.
  ///
  /// In he, this message translates to:
  /// **'חשמל + בנזין'**
  String get powertrainElectricPetrol;

  /// Powertrain.
  ///
  /// In he, this message translates to:
  /// **'חשמל + דיזל'**
  String get powertrainElectricDiesel;

  /// Battery capacity in kWh of an electric vehicle (optional).
  ///
  /// In he, this message translates to:
  /// **'קיבולת סוללה (קוט״ש)'**
  String get vehicleBatteryLabel;

  /// Battery capacity with unit. {value} is already formatted.
  ///
  /// In he, this message translates to:
  /// **'{value} קוט״ש'**
  String vehicleBatteryValue(String value);

  /// Validation: vehicle type missing (GAR-AC-03).
  ///
  /// In he, this message translates to:
  /// **'יש לבחור סוג רכב'**
  String get vehicleTypeRequired;

  /// Validation: powertrain missing (GAR-AC-14).
  ///
  /// In he, this message translates to:
  /// **'יש לבחור שילוב הנעה'**
  String get vehiclePowertrainRequired;

  /// Validation: not a number with up to two decimals.
  ///
  /// In he, this message translates to:
  /// **'יש להזין מספר, למשל 60 או 77.4'**
  String get vehicleBatteryInvalid;

  /// Validation: battery capacity is zero or negative.
  ///
  /// In he, this message translates to:
  /// **'קיבולת הסוללה חייבת להיות גדולה מאפס'**
  String get vehicleBatteryNotPositive;

  /// Validation: battery capacity above the technical limit.
  ///
  /// In he, this message translates to:
  /// **'יש להזין עד 1,000 קוט״ש'**
  String get vehicleBatteryTooLarge;

  /// Validation: make missing (GAR-AC-03).
  ///
  /// In he, this message translates to:
  /// **'יש להזין יצרן'**
  String get vehicleMakeRequired;

  /// Validation: model missing (GAR-AC-03).
  ///
  /// In he, this message translates to:
  /// **'יש להזין דגם'**
  String get vehicleModelRequired;

  /// Validation: year missing (GAR-AC-03).
  ///
  /// In he, this message translates to:
  /// **'יש להזין שנת ייצור'**
  String get vehicleYearRequired;

  /// Validation: year is not a 4-digit number from 1900 to next year.
  ///
  /// In he, this message translates to:
  /// **'יש להזין שנה מ-1900 ועד השנה הבאה'**
  String get vehicleYearInvalid;

  /// Validation: odometer is not a whole number.
  ///
  /// In he, this message translates to:
  /// **'יש להזין מספר שלם'**
  String get vehicleOdometerInvalid;

  /// Validation: negative odometer (GAR-AC-05).
  ///
  /// In he, this message translates to:
  /// **'הקילומטראז׳ לא יכול להיות שלילי'**
  String get vehicleOdometerNegative;

  /// Save failed; nothing was saved and the form is kept (GAR-AC-10).
  ///
  /// In he, this message translates to:
  /// **'הרכב לא נשמר. {reason} הפרטים שהוזנו נשארו בטופס.'**
  String vehicleSaveFailed(String reason);

  /// Image upload failed during save (GAR-AC-06).
  ///
  /// In he, this message translates to:
  /// **'התמונה לא הועלתה, ולכן הרכב לא נשמר. {reason} אפשר לנסות שוב, או להסיר את התמונה ולשמור בלעדיה.'**
  String vehicleImageUploadFailed(String reason);

  /// Shown after the server confirmed the save.
  ///
  /// In he, this message translates to:
  /// **'הרכב נשמר'**
  String get vehicleSaved;

  /// SCR-04 image section title (GAR-FR-07).
  ///
  /// In he, this message translates to:
  /// **'תמונה (לא חובה)'**
  String get vehicleImageLabel;

  /// Allowed image types and size (NFR-16).
  ///
  /// In he, this message translates to:
  /// **'JPG או PNG, עד 10MB.'**
  String get vehicleImageHint;

  /// Takes a photo with the camera.
  ///
  /// In he, this message translates to:
  /// **'צילום'**
  String get vehicleImageTakePhoto;

  /// Chooses a photo from the gallery.
  ///
  /// In he, this message translates to:
  /// **'בחירה מהגלריה'**
  String get vehicleImageChooseFromGallery;

  /// Drops the newly chosen photo before saving.
  ///
  /// In he, this message translates to:
  /// **'הסרת התמונה שנבחרה'**
  String get vehicleImageRemoveSelected;

  /// Explains that a chosen photo is not saved yet.
  ///
  /// In he, this message translates to:
  /// **'התמונה החדשה תישמר יחד עם הרכב.'**
  String get vehicleImagePending;

  /// File storage is not configured in this build.
  ///
  /// In he, this message translates to:
  /// **'תמונות אינן זמינות בגרסה זו של האפליקציה, כי אחסון הקבצים לא הוגדר. אפשר לשמור את הרכב בלי תמונה.'**
  String get vehicleImageUnavailable;

  /// Screen-reader label of a vehicle photo.
  ///
  /// In he, this message translates to:
  /// **'תמונה של {name}'**
  String vehicleImageSemantics(String name);

  /// A saved vehicle photo failed to load.
  ///
  /// In he, this message translates to:
  /// **'לא ניתן להציג את התמונה.'**
  String get vehicleImageLoadFailed;

  /// SCR-05 notice for an archived vehicle.
  ///
  /// In he, this message translates to:
  /// **'הרכב נמצא בארכיון. הפרטים וההיסטוריה שלו נשמרים, ואי אפשר לערוך אותו.'**
  String get vehicleArchivedNotice;

  /// SCR-05 section title.
  ///
  /// In he, this message translates to:
  /// **'פרטי הרכב'**
  String get vehicleDetailsSection;

  /// SCR-05 section title (GAR-FR-05).
  ///
  /// In he, this message translates to:
  /// **'תאריכים חשובים'**
  String get vehicleDatesSection;

  /// SCR-05 when the vehicle disappeared.
  ///
  /// In he, this message translates to:
  /// **'הרכב כבר אינו זמין. ייתכן שנמחק.'**
  String get vehicleUnavailable;

  /// Archive confirmation title.
  ///
  /// In he, this message translates to:
  /// **'להעביר את {name} לארכיון?'**
  String archiveDialogTitle(String name);

  /// Archive confirmation text (GAR-FR-08).
  ///
  /// In he, this message translates to:
  /// **'הרכב יעבור ללשונית הארכיון, והפרטים וההיסטוריה שלו יישמרו. רכב בארכיון אינו ניתן לעריכה ולא יקבל תזכורות פעילות. בגרסה זו אי אפשר להחזיר רכב מהארכיון.'**
  String get archiveDialogBody;

  /// Confirms archiving.
  ///
  /// In he, this message translates to:
  /// **'העברה לארכיון'**
  String get archiveConfirm;

  /// Shown after archiving was confirmed by the server.
  ///
  /// In he, this message translates to:
  /// **'הרכב הועבר לארכיון'**
  String get archiveDone;

  /// Archiving failed.
  ///
  /// In he, this message translates to:
  /// **'הרכב לא הועבר לארכיון. {reason}'**
  String archiveFailed(String reason);

  /// Permanent-deletion confirmation title (GAR-FR-09).
  ///
  /// In he, this message translates to:
  /// **'למחוק את {name} לצמיתות?'**
  String deleteDialogTitle(String name);

  /// Explains the deletion policy before confirmation (GAR-FR-09, GAR-AC-08).
  ///
  /// In he, this message translates to:
  /// **'הרכב וכל הנתונים המשויכים אליו יימחקו לצמיתות, כולל התמונה וכל רשומה שנשמרה עבורו. אי אפשר לבטל את המחיקה. כדי לשמור את ההיסטוריה, אפשר להעביר את הרכב לארכיון במקום זאת.'**
  String get deleteDialogBody;

  /// Confirms permanent deletion.
  ///
  /// In he, this message translates to:
  /// **'מחיקה לצמיתות'**
  String get deleteConfirm;

  /// Shown while deletion runs.
  ///
  /// In he, this message translates to:
  /// **'מוחק את הרכב ואת הנתונים שלו…'**
  String get deleteInProgress;

  /// Shown only after the deletion completed.
  ///
  /// In he, this message translates to:
  /// **'הרכב נמחק'**
  String get deleteDone;

  /// Title when deletion failed part-way.
  ///
  /// In he, this message translates to:
  /// **'המחיקה לא הושלמה'**
  String get deleteFailedTitle;

  /// Deletion failed; it can be retried and resumes automatically.
  ///
  /// In he, this message translates to:
  /// **'{reason} אפשר לנסות שוב עכשיו. אם הרכב כבר הוסתר, המחיקה תושלם גם בפעם הבאה שהאפליקציה תיפתח.'**
  String deleteFailedBody(String reason);

  /// Saves the new odometer value.
  ///
  /// In he, this message translates to:
  /// **'עדכון'**
  String get odometerDialogSave;

  /// Shown after the odometer update was confirmed.
  ///
  /// In he, this message translates to:
  /// **'הקילומטראז׳ עודכן'**
  String get odometerUpdated;

  /// Odometer update failed.
  ///
  /// In he, this message translates to:
  /// **'הקילומטראז׳ לא עודכן. {reason}'**
  String odometerUpdateFailed(String reason);

  /// Network failure or no server confirmation in time (GAR-NFR-07).
  ///
  /// In he, this message translates to:
  /// **'לא התקבל אישור מהשרת. נא לבדוק את החיבור לאינטרנט ולנסות שוב.'**
  String get dataErrorNetwork;

  /// Server denied access (GAR-AC-09).
  ///
  /// In he, this message translates to:
  /// **'אין הרשאה לפעולה זו. נא להתחבר מחדש ולנסות שוב.'**
  String get dataErrorPermission;

  /// Record not found.
  ///
  /// In he, this message translates to:
  /// **'הרכב כבר לא קיים. ייתכן שנמחק במכשיר אחר.'**
  String get dataErrorNotFound;

  /// Change rejected because the vehicle is archived.
  ///
  /// In he, this message translates to:
  /// **'אי אפשר לשנות רכב שנמצא בארכיון.'**
  String get dataErrorNotAllowed;

  /// File above the NFR-16 limit.
  ///
  /// In he, this message translates to:
  /// **'הקובץ גדול מ-10MB. נא לבחור קובץ קטן יותר.'**
  String get dataErrorFileTooLarge;

  /// File type not allowed (NFR-16).
  ///
  /// In he, this message translates to:
  /// **'סוג הקובץ אינו נתמך. אפשר לבחור תמונת JPG או PNG.'**
  String get dataErrorUnsupportedFile;

  /// Camera permission denied or no camera (GAR-FR-07, §9.3).
  ///
  /// In he, this message translates to:
  /// **'אין גישה למצלמה. אפשר לבחור תמונה מהגלריה או להמשיך בלי תמונה.'**
  String get dataErrorCamera;

  /// Photo-library permission denied (§9.3).
  ///
  /// In he, this message translates to:
  /// **'אין גישה לתמונות במכשיר. אפשר לאשר גישה בהגדרות המכשיר, או להמשיך בלי תמונה.'**
  String get dataErrorGallery;

  /// File storage not configured or unreachable.
  ///
  /// In he, this message translates to:
  /// **'שמירת קבצים אינה זמינה כרגע.'**
  String get dataErrorFileStorage;

  /// Upload rejected because the user's total file storage (100 MB) is full.
  ///
  /// In he, this message translates to:
  /// **'נפח האחסון שלך מלא (100MB). נא למחוק תמונות או רכבים שכבר אינם נחוצים ולנסות שוב.'**
  String get dataErrorStorageQuota;

  /// Title of the screen shown when the build's environment configuration is missing or inconsistent; the app then refuses to start.
  ///
  /// In he, this message translates to:
  /// **'לא ניתן להפעיל את CarCare'**
  String get configurationErrorTitle;

  /// Body of the configuration error screen. No technical details for end users.
  ///
  /// In he, this message translates to:
  /// **'גרסה זו של האפליקציה אינה מוגדרת כראוי, ולכן היא לא תתחבר לשרת. נא להתקין את הגרסה הרשמית של האפליקציה.'**
  String get configurationErrorMessage;

  /// Progress label
  ///
  /// In he, this message translates to:
  /// **'טוען רשומות'**
  String get recordsLoading;

  /// Load failure
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את הרשומות. {reason}'**
  String recordsLoadFailed(String reason);

  /// Empty date field
  ///
  /// In he, this message translates to:
  /// **'לא נבחר'**
  String get recordDateNotSet;

  /// Date field
  ///
  /// In he, this message translates to:
  /// **'תאריך'**
  String get recordDateLabel;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש לבחור תאריך'**
  String get recordDateRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'התאריך לא יכול להיות בעתיד'**
  String get recordDateInFuture;

  /// Field label
  ///
  /// In he, this message translates to:
  /// **'קילומטראז׳ (ק״מ)'**
  String get recordOdometerLabel;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין מספר שלם של ק״מ, ספרות בלבד'**
  String get recordOdometerInvalid;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין קילומטראז׳ של עד 2,000,000 ק״מ'**
  String get recordOdometerTooLarge;

  /// Field label
  ///
  /// In he, this message translates to:
  /// **'עלות (₪)'**
  String get recordCostLabel;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין סכום, למשל 450 או 450.50'**
  String get recordAmountInvalid;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'אפשר לכל היותר 2 ספרות אחרי הנקודה'**
  String get recordAmountTooManyDecimals;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין סכום של עד 1,000,000 ₪'**
  String get recordAmountTooLarge;

  /// Form note
  ///
  /// In he, this message translates to:
  /// **'שדות המסומנים ב-* הם שדות חובה.'**
  String get recordFormRequiredNote;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'שמירה'**
  String get recordSave;

  /// Progress label
  ///
  /// In he, this message translates to:
  /// **'שומר, נא להמתין'**
  String get recordSaving;

  /// Save failure
  ///
  /// In he, this message translates to:
  /// **'הרשומה לא נשמרה. {reason} הפרטים שהוזנו נשארו בטופס, ואפשר לנסות שוב.'**
  String recordSaveFailed(String reason);

  /// Button
  ///
  /// In he, this message translates to:
  /// **'עריכה'**
  String get recordEdit;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'מחיקה'**
  String get recordDelete;

  /// Progress label
  ///
  /// In he, this message translates to:
  /// **'מוחק, נא להמתין'**
  String get recordDeleting;

  /// Dialog confirm
  ///
  /// In he, this message translates to:
  /// **'מחיקה'**
  String get recordDeleteConfirm;

  /// Delete failure
  ///
  /// In he, this message translates to:
  /// **'הרשומה לא נמחקה. {reason}'**
  String recordDeleteFailed(String reason);

  /// Missing record
  ///
  /// In he, this message translates to:
  /// **'הרשומה הזו כבר לא קיימת. ייתכן שנמחקה במכשיר אחר.'**
  String get recordUnavailable;

  /// Archived notice
  ///
  /// In he, this message translates to:
  /// **'הרכב בארכיון. הרשומות שלו נשמרות לצפייה ולא ניתן לשנות אותן.'**
  String get recordsArchivedReadOnly;

  /// Liters with unit
  ///
  /// In he, this message translates to:
  /// **'{value} ל׳'**
  String litersValue(String value);

  /// Consumption with unit
  ///
  /// In he, this message translates to:
  /// **'{value} ק״מ/ל׳'**
  String kmPerLiterValue(String value);

  /// Data failure
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לפתוח את הקבצים במכשיר. אפשר לשמור את הרשומה בלי קובץ מצורף.'**
  String get dataErrorFiles;

  /// Data failure
  ///
  /// In he, this message translates to:
  /// **'אין במכשיר אפליקציה שיכולה לפתוח את הקובץ.'**
  String get dataErrorNoAppToOpen;

  /// Event type
  ///
  /// In he, this message translates to:
  /// **'טיפול תקופתי'**
  String get maintenanceTypePeriodic;

  /// Event type
  ///
  /// In he, this message translates to:
  /// **'תיקון'**
  String get maintenanceTypeRepair;

  /// Event type
  ///
  /// In he, this message translates to:
  /// **'בדיקת רכב'**
  String get maintenanceTypeInspection;

  /// Event type
  ///
  /// In he, this message translates to:
  /// **'החלפת חלק'**
  String get maintenanceTypePartReplacement;

  /// Event type
  ///
  /// In he, this message translates to:
  /// **'אירוע מותאם'**
  String get maintenanceTypeCustom;

  /// Source label
  ///
  /// In he, this message translates to:
  /// **'ידני'**
  String get maintenanceSourceManual;

  /// Source label
  ///
  /// In he, this message translates to:
  /// **'מחשבונית'**
  String get maintenanceSourceInvoice;

  /// Field label
  ///
  /// In he, this message translates to:
  /// **'סוג אירוע'**
  String get maintenanceTypeFieldLabel;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש לבחור סוג אירוע'**
  String get maintenanceTypeRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'העלות לא יכולה להיות שלילית'**
  String get maintenanceCostNegative;

  /// Field label
  ///
  /// In he, this message translates to:
  /// **'תיאור'**
  String get maintenanceDescriptionLabel;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'הוספת רשומת תחזוקה'**
  String get maintenanceFormAddTitle;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'עריכת רשומת תחזוקה'**
  String get maintenanceFormEditTitle;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'קובץ מצורף'**
  String get maintenanceAttachmentLabel;

  /// Info
  ///
  /// In he, this message translates to:
  /// **'צירוף קבצים אינו זמין בגרסה זו של האפליקציה כי אחסון הקבצים לא הוגדר. אפשר לשמור את הרשומה בלי קובץ.'**
  String get maintenanceAttachmentUnavailable;

  /// Info
  ///
  /// In he, this message translates to:
  /// **'הקובץ יועלה בעת השמירה.'**
  String get maintenanceAttachmentPending;

  /// Info
  ///
  /// In he, this message translates to:
  /// **'הקובץ המצורף יוסר בעת השמירה.'**
  String get maintenanceAttachmentWillBeRemoved;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הסרת הקובץ'**
  String get maintenanceAttachmentRemove;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'בחירת קובץ (PDF, JPG, PNG)'**
  String get maintenanceAttachmentChooseFile;

  /// Hint
  ///
  /// In he, this message translates to:
  /// **'קובץ אחד לרשומה: JPG, PNG או PDF, עד 10MB.'**
  String get maintenanceAttachmentHint;

  /// Upload failure
  ///
  /// In he, this message translates to:
  /// **'הקובץ לא הועלה, ולכן הרשומה לא נשמרה. {reason} אפשר לנסות שוב, או להסיר את הקובץ ולשמור בלעדיו.'**
  String maintenanceAttachmentUploadFailed(String reason);

  /// Default doc name
  ///
  /// In he, this message translates to:
  /// **'מסמך PDF'**
  String get maintenanceAttachmentPdf;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'פתיחה'**
  String get maintenanceAttachmentOpen;

  /// Open failure
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לפתוח את הקובץ. {reason}'**
  String maintenanceAttachmentOpenFailed(String reason);

  /// Image failure
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את התמונה.'**
  String get maintenanceAttachmentLoadFailed;

  /// Semantics
  ///
  /// In he, this message translates to:
  /// **'תמונה מצורפת'**
  String get maintenanceAttachmentImage;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'רשומת התחזוקה נשמרה'**
  String get maintenanceSaved;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'רשומת התחזוקה נמחקה'**
  String get maintenanceDeleted;

  /// Dialog title
  ///
  /// In he, this message translates to:
  /// **'ליצור תזכורת לטיפול הבא?'**
  String get nextServiceTitle;

  /// Dialog body
  ///
  /// In he, this message translates to:
  /// **'טיפול תקופתי נדרש בדרך כלל שוב בעוד כ-6 חודשים. אפשר לשנות את התאריך.'**
  String get nextServiceBody;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'תאריך מוצע'**
  String get nextServiceDateLabel;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'שינוי תאריך'**
  String get nextServiceChangeDate;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'יצירת תזכורת'**
  String get nextServiceAccept;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'לא עכשיו'**
  String get nextServiceDecline;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'נקבעה תזכורת לטיפול הבא ל-{date}'**
  String nextServiceSaved(String date);

  /// Failure
  ///
  /// In he, this message translates to:
  /// **'התזכורת לא נשמרה. {reason}'**
  String nextServiceFailed(String reason);

  /// Title
  ///
  /// In he, this message translates to:
  /// **'היסטוריית תחזוקה'**
  String get maintenanceHistoryTitle;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הוספת רשומה'**
  String get maintenanceAdd;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'אין עדיין רשומות תחזוקה'**
  String get maintenanceEmptyTitle;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'כדאי לתעד טיפולים ותיקונים כדי לשמור את ההיסטוריה המלאה של הרכב.'**
  String get maintenanceEmptyBody;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'לא תועדו טיפולים לרכב הזה.'**
  String get maintenanceEmptyArchivedBody;

  /// Stat
  ///
  /// In he, this message translates to:
  /// **'רשומות'**
  String get maintenanceCountLabel;

  /// Stat
  ///
  /// In he, this message translates to:
  /// **'עלות כוללת'**
  String get maintenanceTotalLabel;

  /// Tag
  ///
  /// In he, this message translates to:
  /// **'קובץ מצורף'**
  String get maintenanceHasAttachment;

  /// List
  ///
  /// In he, this message translates to:
  /// **'ללא עלות'**
  String get maintenanceNoCost;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'רשומת תחזוקה'**
  String get maintenanceDetailsTitle;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'פרטים'**
  String get maintenanceDetailsSection;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'חשבונית'**
  String get maintenanceInvoiceLink;

  /// Value
  ///
  /// In he, this message translates to:
  /// **'מקושרת לחשבונית שאושרה'**
  String get maintenanceInvoiceLinked;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'למחוק את רשומת התחזוקה?'**
  String get maintenanceDeleteTitle;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'הרשומה והקובץ המצורף יימחקו לצמיתות, והעלות שלה תוסר מסיכום ההוצאות.'**
  String get maintenanceDeleteBody;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'יומן תדלוקים'**
  String get fuelLogTitle;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הוספת תדלוק'**
  String get fuelAdd;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'הוספת תדלוק'**
  String get fuelFormAddTitle;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'עריכת תדלוק'**
  String get fuelFormEditTitle;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'ליטרים'**
  String get fuelLitersLabel;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'סכום ששולם (₪)'**
  String get fuelAmountLabel;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'קילומטראז׳ בעת התדלוק (ק״מ)'**
  String get fuelOdometerLabel;

  /// Switch
  ///
  /// In he, this message translates to:
  /// **'מיכל מלא'**
  String get fuelFullTankLabel;

  /// Hint
  ///
  /// In he, this message translates to:
  /// **'יש לכבות בתדלוק חלקי. הצריכה מחושבת ממיכל מלא למיכל מלא.'**
  String get fuelFullTankHint;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין כמות ליטרים'**
  String get fuelLitersRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין ליטרים, למשל 40 או 40.5'**
  String get fuelLitersInvalid;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'כמות הליטרים חייבת להיות גדולה מאפס'**
  String get fuelLitersNotPositive;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין עד 1,000 ליטרים'**
  String get fuelLitersTooLarge;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את הסכום ששולם'**
  String get fuelAmountRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'הסכום חייב להיות גדול מאפס'**
  String get fuelAmountNotPositive;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את הקילומטראז׳'**
  String get fuelOdometerRequired;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'נמוך מהתדלוק הקודם'**
  String get fuelDecreaseTitle;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'הקילומטראז׳ שהוזן ({odometer}) נמוך מזה של התדלוק הקודם ({previous} ב-{date}). אפשר לתקן אותו, או לאשר שהוא נכון. תדלוק שאושר כך לא ישמש לחישוב הצריכה.'**
  String fuelDecreaseBody(String odometer, String previous, String date);

  /// Button
  ///
  /// In he, this message translates to:
  /// **'תיקון'**
  String get fuelDecreaseCorrect;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'אישור ושמירה'**
  String get fuelDecreaseConfirm;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'התדלוק נשמר'**
  String get fuelSaved;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'התדלוק נמחק'**
  String get fuelDeleted;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'למחוק את התדלוק?'**
  String get fuelDeleteTitle;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'צריכת דלק'**
  String get fuelConsumptionTitle;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'תוצאה אחרונה'**
  String get fuelLatestConsumption;

  /// No result
  ///
  /// In he, this message translates to:
  /// **'אין עדיין מספיק נתונים'**
  String get fuelNotEnoughData;

  /// No result
  ///
  /// In he, this message translates to:
  /// **'הצריכה מחושבת בין שני תדלוקים של מיכל מלא. יש להוסיף תדלוקים עם סימון \"מיכל מלא\" כדי לראות אותה.'**
  String get fuelNotEnoughDataBody;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'מגמה'**
  String get fuelTrendTitle;

  /// No trend
  ///
  /// In he, this message translates to:
  /// **'אין עדיין מספיק תוצאות למגמה. מגמה מוצגת החל משתי תוצאות צריכה.'**
  String get fuelTrendNotEnough;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'ממוצע'**
  String get fuelTrendAverage;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'שינוי מהתוצאה הקודמת'**
  String get fuelTrendChange;

  /// Trend
  ///
  /// In he, this message translates to:
  /// **'שיפור'**
  String get fuelTrendBetter;

  /// Trend
  ///
  /// In he, this message translates to:
  /// **'הרעה'**
  String get fuelTrendWorse;

  /// Trend
  ///
  /// In he, this message translates to:
  /// **'ללא שינוי'**
  String get fuelTrendSame;

  /// Semantics
  ///
  /// In he, this message translates to:
  /// **'תרשים צריכה של {count} תוצאות'**
  String fuelTrendChartLabel(String count);

  /// Section
  ///
  /// In he, this message translates to:
  /// **'תדלוקים'**
  String get fuelHistoryTitle;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'אין עדיין תדלוקים'**
  String get fuelEmptyTitle;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'כדאי לרשום כל תדלוק כדי לעקוב אחרי צריכת הדלק והעלויות.'**
  String get fuelEmptyBody;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'לא נרשמו תדלוקים לרכב הזה.'**
  String get fuelEmptyArchivedBody;

  /// Tag
  ///
  /// In he, this message translates to:
  /// **'מיכל מלא'**
  String get fuelFullTag;

  /// Tag
  ///
  /// In he, this message translates to:
  /// **'חלקי'**
  String get fuelPartialTag;

  /// Tag
  ///
  /// In he, this message translates to:
  /// **'לא בחישוב: קילומטראז׳ נמוך מהקודם'**
  String get fuelExcludedDecrease;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'דלק'**
  String get expenseCategoryFuel;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'תחזוקה ותיקונים'**
  String get expenseCategoryMaintenance;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'ביטוח'**
  String get expenseCategoryInsurance;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'רישוי ואגרות'**
  String get expenseCategoryLicensing;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'צמיגים'**
  String get expenseCategoryTires;

  /// Category
  ///
  /// In he, this message translates to:
  /// **'אחר'**
  String get expenseCategoryOther;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'הוצאות'**
  String get expensesTitle;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הוספת הוצאה'**
  String get expenseAdd;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'הוספת הוצאה'**
  String get expenseFormAddTitle;

  /// Title
  ///
  /// In he, this message translates to:
  /// **'עריכת הוצאה'**
  String get expenseFormEditTitle;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'סכום (₪)'**
  String get expenseAmountLabel;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'קטגוריה'**
  String get expenseCategoryLabel;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'רכב'**
  String get expenseVehicleLabel;

  /// Field
  ///
  /// In he, this message translates to:
  /// **'הערה'**
  String get expenseNoteLabel;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש להזין סכום'**
  String get expenseAmountRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'הסכום חייב להיות גדול מאפס'**
  String get expenseAmountNotPositive;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש לבחור קטגוריה'**
  String get expenseCategoryRequired;

  /// Field error
  ///
  /// In he, this message translates to:
  /// **'יש לבחור רכב'**
  String get expenseVehicleRequired;

  /// Info
  ///
  /// In he, this message translates to:
  /// **'תדלוקים מיומן התדלוקים נכללים בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות דלק שלא נרשמו שם, כדי שלא ייספרו פעמיים.'**
  String get expenseAutoFuelNote;

  /// Info
  ///
  /// In he, this message translates to:
  /// **'עלויות מהיסטוריית התחזוקה נכללות בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות שלא נרשמו שם, כדי שלא ייספרו פעמיים.'**
  String get expenseAutoMaintenanceNote;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'ההוצאה נשמרה'**
  String get expenseSaved;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'ההוצאה נמחקה'**
  String get expenseDeleted;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'למחוק את ההוצאה?'**
  String get expenseDeleteTitle;

  /// Dialog
  ///
  /// In he, this message translates to:
  /// **'ההוצאה תימחק לצמיתות ותוסר מהסיכום.'**
  String get expenseDeleteBody;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'סיכום חודשי'**
  String get expensesMonthlySummary;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'סך הכול לחודש'**
  String get expensesMonthTotal;

  /// Tooltip
  ///
  /// In he, this message translates to:
  /// **'החודש הקודם'**
  String get expensesPreviousMonth;

  /// Tooltip
  ///
  /// In he, this message translates to:
  /// **'החודש הבא'**
  String get expensesNextMonth;

  /// Empty month
  ///
  /// In he, this message translates to:
  /// **'אין נתונים'**
  String get expensesNoData;

  /// Empty month
  ///
  /// In he, this message translates to:
  /// **'לא נרשמו לרכב הזה הוצאות, תדלוקים, טעינות או עלויות תחזוקה בחודש הזה.'**
  String get expensesNoDataBody;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'רשימת הוצאות'**
  String get expensesListTitle;

  /// Filter
  ///
  /// In he, this message translates to:
  /// **'טווח תאריכים'**
  String get expensesFilterRange;

  /// Range
  ///
  /// In he, this message translates to:
  /// **'{start} – {end}'**
  String expensesRangeValue(String start, String end);

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הצגת החודש שנבחר'**
  String get expensesFilterReset;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'סך הכול לטווח'**
  String get expensesRangeTotal;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'אין הוצאות בטווח התאריכים הזה.'**
  String get expensesRangeEmpty;

  /// Source tag
  ///
  /// In he, this message translates to:
  /// **'הוצאה'**
  String get expensesSourceManual;

  /// Source tag
  ///
  /// In he, this message translates to:
  /// **'יומן תדלוקים'**
  String get expensesSourceFuel;

  /// Source tag
  ///
  /// In he, this message translates to:
  /// **'יומן טיפולים'**
  String get expensesSourceMaintenance;

  /// Empty
  ///
  /// In he, this message translates to:
  /// **'כדי להתחיל לעקוב אחרי הוצאות, יש להוסיף רכב.'**
  String get expensesNoVehicles;

  /// Vehicle option
  ///
  /// In he, this message translates to:
  /// **'{name} (בארכיון)'**
  String expensesArchivedVehicle(String name);

  /// Note
  ///
  /// In he, this message translates to:
  /// **'כולל אוטומטית תדלוקים, טעינות ועלויות תחזוקה.'**
  String get expensesIncludesNote;

  /// Card title
  ///
  /// In he, this message translates to:
  /// **'הוצאות · {month}'**
  String dashboardMonthExpenses(String month);

  /// Quick action
  ///
  /// In he, this message translates to:
  /// **'הוספת טיפול'**
  String get dashboardAddMaintenance;

  /// Section
  ///
  /// In he, this message translates to:
  /// **'תיעוד ועלויות'**
  String get vehicleRecordsSection;

  /// Field error: date outside the supported calendar range
  ///
  /// In he, this message translates to:
  /// **'יש לבחור תאריך תקין'**
  String get recordDateInvalid;

  /// Field error: description or note longer than the limit, counted as stored (emoji count 2 or more)
  ///
  /// In he, this message translates to:
  /// **'הטקסט ארוך מדי (עד {max}). אימוג׳י וחלק מהסמלים נספרים כ-2 או יותר.'**
  String recordTextTooLong(int max);

  /// Dashboard button: opens invoice scanning (INV-FR-11)
  ///
  /// In he, this message translates to:
  /// **'סריקת חשבונית'**
  String get dashboardScanInvoice;

  /// SCR-12 title
  ///
  /// In he, this message translates to:
  /// **'סריקת חשבונית'**
  String get invoiceScanTitle;

  /// Vehicle the invoice belongs to
  ///
  /// In he, this message translates to:
  /// **'רכב'**
  String get invoiceVehicleLabel;

  /// SCR-12 intro
  ///
  /// In he, this message translates to:
  /// **'אפשר לצלם חשבונית טיפול או לבחור קובץ. נקרא ממנה את התאריך, הסוג, התיאור והעלות, והפרטים ייבדקו על ידך לפני שמשהו נשמר.'**
  String get invoiceChooseIntro;

  /// Button: camera
  ///
  /// In he, this message translates to:
  /// **'צילום חשבונית'**
  String get invoiceTakePhoto;

  /// Allowed invoice files (INV-FR-02)
  ///
  /// In he, this message translates to:
  /// **'JPG, PNG או PDF, עד 10MB.'**
  String get invoiceFileHint;

  /// Button: opens the maintenance form instead (INV-FR-09/10)
  ///
  /// In he, this message translates to:
  /// **'הזנה ידנית'**
  String get invoiceEnterManually;

  /// Camera permission denied (INV-FR-09)
  ///
  /// In he, this message translates to:
  /// **'המצלמה אינה זמינה או שההרשאה נדחתה. אפשר לבחור קובץ או להזין את הפרטים ידנית.'**
  String get invoiceCameraDenied;

  /// Scanning unavailable in this build (no file storage)
  ///
  /// In he, this message translates to:
  /// **'סריקת חשבוניות אינה זמינה כרגע, כי אחסון הקבצים המאובטח לא הוגדר. אפשר להזין את הפרטים ידנית.'**
  String get invoiceUnavailable;

  /// Privacy notice title (INV-FR-07, W12b)
  ///
  /// In he, this message translates to:
  /// **'לפני הסריקה הראשונה'**
  String get invoicePrivacyTitle;

  /// Privacy notice text (INV-FR-07)
  ///
  /// In he, this message translates to:
  /// **'כדי לקרוא את החשבונית, התמונה או הקובץ שלה נשלחים לשירות AI חיצוני (Google Gemini). נשלחת רק החשבונית – לא פרטי החשבון ולא מספר הרישוי. החשבונית נשמרת גם באופן פרטי בחשבון שלך, ורק לך יש גישה אליה. שום דבר לא נשמר בהיסטוריית הטיפולים לפני הבדיקה והאישור שלך.'**
  String get invoicePrivacyBody;

  /// Privacy notice: consent
  ///
  /// In he, this message translates to:
  /// **'הסכמה ושליחה'**
  String get invoicePrivacyAgree;

  /// Privacy notice: decline (INV-FR-08)
  ///
  /// In he, this message translates to:
  /// **'לא לשלוח'**
  String get invoicePrivacyDecline;

  /// After declining consent
  ///
  /// In he, this message translates to:
  /// **'החשבונית לא נשלחה'**
  String get invoiceDeclinedTitle;

  /// After declining consent (INV-FR-08)
  ///
  /// In he, this message translates to:
  /// **'ללא הסכמה החשבונית אינה נשלחת לשירות ה-AI. אפשר להזין את פרטי הטיפול ידנית.'**
  String get invoiceDeclinedBody;

  /// Button: back to the start
  ///
  /// In he, this message translates to:
  /// **'בחירת חשבונית אחרת'**
  String get invoiceChooseAnother;

  /// Loading: uploading the file
  ///
  /// In he, this message translates to:
  /// **'שומרים את החשבונית באופן מאובטח…'**
  String get invoiceUploading;

  /// Loading: AI extraction (NFR-02)
  ///
  /// In he, this message translates to:
  /// **'קוראים את החשבונית…'**
  String get invoiceReading;

  /// Loading hint
  ///
  /// In he, this message translates to:
  /// **'זה לוקח בדרך כלל כמה שניות.'**
  String get invoiceReadingHint;

  /// Upload or save of the invoice failed (INV-FR-02)
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה לשמור את החשבונית. {reason}'**
  String invoiceUploadFailed(String reason);

  /// AI extraction failed (INV-FR-10)
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה לקרוא את החשבונית. {reason}'**
  String invoiceReadFailed(String reason);

  /// Review screen intro (INV-FR-03/05)
  ///
  /// In he, this message translates to:
  /// **'כדאי לבדוק את הפרטים שנקראו מהחשבונית ולתקן לפי הצורך. שום דבר לא נשמר לפני לחיצה על ״אישור ושמירה״.'**
  String get invoiceReviewIntro;

  /// Review screen: AI output may be wrong (NFR-13)
  ///
  /// In he, this message translates to:
  /// **'הפרטים נקראו אוטומטית בעזרת AI ועשויים להכיל טעויות.'**
  String get invoiceAiNotice;

  /// Review: number of missing fields (INV-FR-04)
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{שדה אחד לא נקרא מהחשבונית ומסומן להזנה ידנית.} other{{count} שדות לא נקראו מהחשבונית ומסומנים להזנה ידנית.}}'**
  String invoiceMissingCount(int count);

  /// Marks a missing or unreadable field (INV-FR-04); shown with an icon, not by colour only
  ///
  /// In he, this message translates to:
  /// **'לא נקרא מהחשבונית – יש להזין ידנית'**
  String get invoiceFieldNotRead;

  /// Creates the maintenance record (INV-FR-05)
  ///
  /// In he, this message translates to:
  /// **'אישור ושמירה'**
  String get invoiceConfirmSave;

  /// Leaves the review; no record is created (INV-FR-05)
  ///
  /// In he, this message translates to:
  /// **'ביטול ללא שמירה'**
  String get invoiceCancelReview;

  /// After confirming (INV-FR-06)
  ///
  /// In he, this message translates to:
  /// **'הטיפול נשמר בהיסטוריה עם התווית ״מחשבונית״'**
  String get invoiceSaved;

  /// Confirm leaving the review
  ///
  /// In he, this message translates to:
  /// **'לצאת בלי לשמור?'**
  String get invoiceDiscardTitle;

  /// Confirm leaving the review (INV-FR-05)
  ///
  /// In he, this message translates to:
  /// **'לא תיווצר רשומת טיפול מהחשבונית הזו.'**
  String get invoiceDiscardBody;

  /// Confirm leaving
  ///
  /// In he, this message translates to:
  /// **'יציאה בלי שמירה'**
  String get invoiceDiscardConfirm;

  /// Stay on the review
  ///
  /// In he, this message translates to:
  /// **'המשך בדיקה'**
  String get invoiceKeepReviewing;

  /// Review: label of the invoice preview
  ///
  /// In he, this message translates to:
  /// **'החשבונית'**
  String get invoicePreviewLabel;

  /// AI failure: network
  ///
  /// In he, this message translates to:
  /// **'אין חיבור לשירות ה-AI. כדאי לבדוק את החיבור לאינטרנט ולנסות שוב.'**
  String get aiErrorNetwork;

  /// AI failure: no answer within 30 s (NFR-02)
  ///
  /// In he, this message translates to:
  /// **'שירות ה-AI לא ענה בזמן. אפשר לנסות שוב.'**
  String get aiErrorTimeout;

  /// AI failure: service unavailable
  ///
  /// In he, this message translates to:
  /// **'שירות ה-AI אינו זמין כרגע. אפשר לנסות שוב מאוחר יותר.'**
  String get aiErrorUnavailable;

  /// AI failure: quota exceeded
  ///
  /// In he, this message translates to:
  /// **'שירות ה-AI הגיע למגבלת השימוש שלו כרגע. אפשר לנסות שוב מאוחר יותר.'**
  String get aiErrorQuota;

  /// AI failure: client-side call limit
  ///
  /// In he, this message translates to:
  /// **'נשלחו יותר מדי בקשות בזמן קצר. כדאי להמתין דקה ולנסות שוב.'**
  String get aiErrorRateLimited;

  /// AI failure: blocked by safety filters
  ///
  /// In he, this message translates to:
  /// **'שירות ה-AI לא יכול היה לעבד את הבקשה הזו.'**
  String get aiErrorBlocked;

  /// AI failure: unusable answer
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה להשתמש בתשובה של שירות ה-AI. אפשר לנסות שוב.'**
  String get aiErrorInvalidResponse;

  /// AI failure: not configured
  ///
  /// In he, this message translates to:
  /// **'שירות ה-AI אינו מוגדר בגרסה הזו של האפליקציה.'**
  String get aiErrorNotConfigured;

  /// Maintenance details: section and viewer title for the invoice the record was created from (MNT US03 AC4)
  ///
  /// In he, this message translates to:
  /// **'החשבונית המקורית'**
  String get maintenanceInvoiceOriginal;

  /// Button: opens the invoice image full screen, with zoom
  ///
  /// In he, this message translates to:
  /// **'צפייה בחשבונית'**
  String get invoiceViewOriginal;

  /// Screen reader label of the invoice image
  ///
  /// In he, this message translates to:
  /// **'תמונת החשבונית המקורית'**
  String get invoiceOriginalImage;

  /// Screen reader label while the invoice loads
  ///
  /// In he, this message translates to:
  /// **'טוענים את החשבונית…'**
  String get invoiceOriginalLoading;

  /// Loading the invoice or its file failed
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה לטעון את החשבונית המקורית. {reason}'**
  String invoiceOriginalLoadFailed(String reason);

  /// The linked invoice no longer exists or isn't linked to this record
  ///
  /// In he, this message translates to:
  /// **'החשבונית המקורית אינה זמינה עוד.'**
  String get invoiceOriginalMissing;

  /// No file storage in this build
  ///
  /// In he, this message translates to:
  /// **'לא ניתן להציג את החשבונית המקורית בגרסה הזו של האפליקציה, כי אחסון הקבצים המאובטח לא הוגדר.'**
  String get invoiceOriginalStorageUnavailable;

  /// Full-screen invoice viewer hint
  ///
  /// In he, this message translates to:
  /// **'אפשר להגדיל ולהזיז בעזרת שתי אצבעות.'**
  String get invoiceViewerZoomHint;

  /// SCR-10 title
  ///
  /// In he, this message translates to:
  /// **'עוזר AI'**
  String get assistantTitle;

  /// SCR-10 disclaimer (AI-FR-02/03/09, NFR-13)
  ///
  /// In he, this message translates to:
  /// **'התשובות נוצרות על ידי AI ‏(Google Gemini) ומהוות הכוונה כללית בלבד, לא אבחון מקצועי. נשלחות רק השאלה שלך, ואם בחרת רכב – פרטיו ורשומותיו, ללא מספר הרישוי. השיחה לא נשמרת.'**
  String get assistantDisclaimer;

  /// Vehicle selector label (AI-FR-02)
  ///
  /// In he, this message translates to:
  /// **'רכב להקשר (אופציונלי)'**
  String get assistantVehicleLabel;

  /// Selector option: no vehicle context
  ///
  /// In he, this message translates to:
  /// **'ללא רכב – שאלה כללית'**
  String get assistantNoVehicle;

  /// Loading the chosen vehicle's records
  ///
  /// In he, this message translates to:
  /// **'טוענים את רשומות הרכב…'**
  String get assistantLoadingRecords;

  /// Records of the chosen vehicle failed to load
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה לטעון את רשומות הרכב. {reason}'**
  String assistantRecordsFailed(String reason);

  /// Chosen vehicle without maintenance data (AI-FR-04)
  ///
  /// In he, this message translates to:
  /// **'אין עדיין רשומות טיפול לרכב הזה, ולכן התשובות יהיו כלליות.'**
  String get assistantNoMaintenance;

  /// Button: history analysis (AI-FR-06)
  ///
  /// In he, this message translates to:
  /// **'ניתוח היסטוריה'**
  String get assistantAnalyze;

  /// Shown when no vehicle is chosen
  ///
  /// In he, this message translates to:
  /// **'יש לבחור רכב כדי לנתח את היסטוריית הטיפולים וההוצאות שלו.'**
  String get assistantAnalyzeHint;

  /// Empty conversation hint
  ///
  /// In he, this message translates to:
  /// **'אפשר לשאול כל שאלה על הרכב, למשל: ״כל כמה זמן כדאי להחליף שמן?״'**
  String get assistantEmpty;

  /// Question field label; also the screen reader label of the user's messages
  ///
  /// In he, this message translates to:
  /// **'השאלה שלך'**
  String get assistantQuestionLabel;

  /// Send button tooltip
  ///
  /// In he, this message translates to:
  /// **'שליחה'**
  String get assistantSend;

  /// Loading indicator (AI-FR-08, NFR-02)
  ///
  /// In he, this message translates to:
  /// **'מכינים תשובה…'**
  String get assistantThinking;

  /// AI request failed (AI-FR-08)
  ///
  /// In he, this message translates to:
  /// **'לא התקבלה תשובה. {reason}'**
  String assistantFailed(String reason);

  /// Label on every AI answer (AI-FR-03, NFR-13)
  ///
  /// In he, this message translates to:
  /// **'הכוונת AI · לא אבחון מקצועי'**
  String get assistantGuidanceTag;

  /// Safety or mechanical question (AI-FR-05, US-07 AC-4)
  ///
  /// In he, this message translates to:
  /// **'ייתכן שמדובר בתקלה בטיחותית או מכנית. זו אינה אבחנה מקצועית – כדאי לבדוק את הרכב אצל מכונאי מוסמך.'**
  String get assistantSafetyNotice;

  /// Answer for a vehicle without maintenance data (AI-FR-04)
  ///
  /// In he, this message translates to:
  /// **'אין רשומות טיפול לרכב, ולכן זו תשובה כללית.'**
  String get assistantGeneralAnswerNote;

  /// Basis of a general answer
  ///
  /// In he, this message translates to:
  /// **'מבוסס על: ידע כללי, ללא נתוני רכב'**
  String get assistantBasisGeneral;

  /// Basis: number of maintenance records
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =0{אין רשומות טיפול} =1{רשומת טיפול אחת} other{{count} רשומות טיפול}}'**
  String assistantMaintenanceCount(int count);

  /// Basis: number of other costs (expenses and refuels)
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =0{אין הוצאות נוספות} =1{הוצאה נוספת אחת} other{{count} הוצאות נוספות}}'**
  String assistantCostCount(int count);

  /// Basis of an answer or analysis (AI-FR-06)
  ///
  /// In he, this message translates to:
  /// **'מבוסס על: {vehicle} · {maintenance} · {costs}'**
  String assistantBasisVehicle(
    String vehicle,
    String maintenance,
    String costs,
  );

  /// Basis: period of the records
  ///
  /// In he, this message translates to:
  /// **'({from} – {to})'**
  String assistantBasisPeriod(String from, String to);

  /// The user's analysis request in the conversation
  ///
  /// In he, this message translates to:
  /// **'ניתוח היסטוריה: {vehicle}'**
  String assistantAnalysisRequest(String vehicle);

  /// Analysis result title
  ///
  /// In he, this message translates to:
  /// **'ניתוח היסטוריה'**
  String get assistantAnalysisTitle;

  /// Analysis section
  ///
  /// In he, this message translates to:
  /// **'חזרות'**
  String get assistantRepeats;

  /// Analysis section
  ///
  /// In he, this message translates to:
  /// **'הוצאות חריגות'**
  String get assistantUnusualCosts;

  /// Analysis section
  ///
  /// In he, this message translates to:
  /// **'תצפיות'**
  String get assistantObservations;

  /// Analysis section (AI-FR-07)
  ///
  /// In he, this message translates to:
  /// **'הצעות (הכוונה בלבד)'**
  String get assistantSuggestions;

  /// Analysis found nothing
  ///
  /// In he, this message translates to:
  /// **'לא נמצאו חזרות או הוצאות חריגות בנתונים הקיימים.'**
  String get assistantNothingFound;

  /// Few records (AI-FR-07, US-10 AC-2)
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{יש רק רשומה אחת, ולכן הניתוח מוגבל ואינו מסקנה חד-משמעית.} other{יש רק {count} רשומות, ולכן הניתוח מוגבל ואינו מסקנה חד-משמעית.}}'**
  String assistantLimited(int count);

  /// No records: nothing is sent (AI-FR-07)
  ///
  /// In he, this message translates to:
  /// **'אין מספיק נתונים לניתוח. אפשר להוסיף רשומות טיפול או הוצאות לרכב ולנסות שוב.'**
  String get assistantNotEnoughData;

  /// SCR-09 title; dashboard section; vehicle details link
  ///
  /// In he, this message translates to:
  /// **'תזכורות'**
  String get remindersTitle;

  /// SCR-09 tab
  ///
  /// In he, this message translates to:
  /// **'קרובות'**
  String get remindersTabUpcoming;

  /// SCR-09 tab
  ///
  /// In he, this message translates to:
  /// **'באיחור'**
  String get remindersTabOverdue;

  /// SCR-09 tab
  ///
  /// In he, this message translates to:
  /// **'הושלמו'**
  String get remindersTabCompleted;

  /// Tab label with the number of reminders
  ///
  /// In he, this message translates to:
  /// **'{label} ({count})'**
  String remindersTabWithCount(String label, int count);

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'אין תזכורות קרובות'**
  String get remindersEmptyUpcomingTitle;

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'תזכורות נוצרות מתאריכי תפוגת הביטוח והרישוי של הרכב, ולאחר רישום טיפול תקופתי.'**
  String get remindersEmptyUpcomingBody;

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'אין תזכורות באיחור'**
  String get remindersEmptyOverdueTitle;

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'תזכורות שתאריכן חלף ולא סומנו כהושלמו יופיעו כאן.'**
  String get remindersEmptyOverdueBody;

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'אין תזכורות שהושלמו'**
  String get remindersEmptyCompletedTitle;

  /// Empty tab
  ///
  /// In he, this message translates to:
  /// **'תזכורות שסימנת כהושלמו יופיעו כאן.'**
  String get remindersEmptyCompletedBody;

  /// SCR-09 without an active vehicle (D11)
  ///
  /// In he, this message translates to:
  /// **'אין רכב פעיל. תזכורות מוצגות לרכבים פעילים בלבד.'**
  String get remindersNoVehicle;

  /// Reminder type
  ///
  /// In he, this message translates to:
  /// **'חידוש ביטוח'**
  String get reminderTypeInsurance;

  /// Reminder type
  ///
  /// In he, this message translates to:
  /// **'חידוש רישיון רכב'**
  String get reminderTypeLicense;

  /// Reminder type
  ///
  /// In he, this message translates to:
  /// **'טיפול תקופתי הבא'**
  String get reminderTypeNextService;

  /// Reminder state tag
  ///
  /// In he, this message translates to:
  /// **'קרובה'**
  String get reminderStateUpcoming;

  /// Reminder state tag (never colour only, NFR-07)
  ///
  /// In he, this message translates to:
  /// **'באיחור'**
  String get reminderStateOverdue;

  /// Reminder state tag
  ///
  /// In he, this message translates to:
  /// **'הושלמה'**
  String get reminderStateCompleted;

  /// Reminder state tag: turned off
  ///
  /// In he, this message translates to:
  /// **'מושבתת'**
  String get reminderStateDisabled;

  /// Reminder due date
  ///
  /// In he, this message translates to:
  /// **'מועד: {date}'**
  String reminderDueOn(String date);

  /// Days until the due date
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =0{היום} =1{מחר} =2{בעוד יומיים} other{בעוד {count} ימים}}'**
  String reminderDaysLeft(int count);

  /// Days since the due date
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{באיחור של יום} =2{באיחור של יומיים} other{באיחור של {count} ימים}}'**
  String reminderDaysOverdue(int count);

  /// Reminder details title
  ///
  /// In he, this message translates to:
  /// **'פרטי תזכורת'**
  String get reminderDetailsTitle;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'רכב'**
  String get reminderVehicleLabel;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'תאריך יעד'**
  String get reminderDueLabel;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'מצב'**
  String get reminderStatusLabel;

  /// Label
  ///
  /// In he, this message translates to:
  /// **'התראות'**
  String get reminderNotificationsLabel;

  /// How notifications are sent (REM-FR-03)
  ///
  /// In he, this message translates to:
  /// **'יום לפני ובמועד, בשעה 09:00'**
  String get reminderNotificationsSchedule;

  /// Completed, off or overdue reminder
  ///
  /// In he, this message translates to:
  /// **'לא נשלחות התראות'**
  String get reminderNotificationsNone;

  /// Overdue reminder (REM-FR-07)
  ///
  /// In he, this message translates to:
  /// **'התאריך חלף והתזכורת לא סומנה כהושלמה. לא יישלחו התראות נוספות.'**
  String get reminderOverdueNote;

  /// Turned-off reminder
  ///
  /// In he, this message translates to:
  /// **'התזכורת מושבתת, ולא יישלחו עבורה התראות.'**
  String get reminderDisabledNote;

  /// Insurance or licence reminder
  ///
  /// In he, this message translates to:
  /// **'התאריך נלקח מפרטי הרכב. כדי לשנות אותו, יש לערוך את הרכב.'**
  String get reminderFromVehicleNote;

  /// Button (REM-FR-05)
  ///
  /// In he, this message translates to:
  /// **'סימון כהושלמה'**
  String get reminderMarkDone;

  /// Confirmation title
  ///
  /// In he, this message translates to:
  /// **'לסמן את התזכורת כהושלמה?'**
  String get reminderMarkDoneTitle;

  /// Confirmation body (insurance or licence, D5)
  ///
  /// In he, this message translates to:
  /// **'ההתראות לתאריך זה ייפסקו. לאחר החידוש, יש לעדכן את תאריך התפוגה החדש בפרטי הרכב, ותיווצר תזכורת חדשה.'**
  String get reminderMarkDoneBody;

  /// Button (REM-FR-01)
  ///
  /// In he, this message translates to:
  /// **'השבתת התזכורת'**
  String get reminderTurnOff;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הפעלת התזכורת'**
  String get reminderTurnOn;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'התזכורת סומנה כהושלמה'**
  String get reminderCompleted;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'התזכורת הושבתה. לא יישלחו עבורה התראות.'**
  String get reminderTurnedOff;

  /// Snack bar
  ///
  /// In he, this message translates to:
  /// **'התזכורת הופעלה'**
  String get reminderTurnedOn;

  /// Failure (REM-FR-11)
  ///
  /// In he, this message translates to:
  /// **'השינוי לא נשמר. {reason}'**
  String reminderActionFailed(String reason);

  /// Reminder deleted
  ///
  /// In he, this message translates to:
  /// **'התזכורת אינה קיימת עוד. ייתכן שהתאריך שלה נמחק מפרטי הרכב.'**
  String get reminderNotFound;

  /// Notification of an unavailable vehicle (D11)
  ///
  /// In he, this message translates to:
  /// **'התזכורת אינה זמינה. ייתכן שהרכב הועבר לארכיון או נמחק.'**
  String get reminderUnavailable;

  /// Completed next-service reminder
  ///
  /// In he, this message translates to:
  /// **'רשומת טיפול'**
  String get reminderLinkedRecordLabel;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'הצגת רשומת הטיפול'**
  String get reminderOpenRecord;

  /// D12
  ///
  /// In he, this message translates to:
  /// **'רשומת הטיפול שנשמרה בהשלמה נמחקה.'**
  String get reminderRecordDeleted;

  /// Maintenance form title when completing a reminder
  ///
  /// In he, this message translates to:
  /// **'השלמת טיפול'**
  String get reminderCompleteServiceTitle;

  /// Maintenance form note when completing a reminder (REM-FR-05)
  ///
  /// In he, this message translates to:
  /// **'פרטי הטיפול יישמרו ביומן הטיפולים, והתזכורת תסומן כהושלמה.'**
  String get reminderCompleteServiceNote;

  /// Snack bar (REM-AC-03)
  ///
  /// In he, this message translates to:
  /// **'הטיפול נשמר והתזכורת סומנה כהושלמה'**
  String get reminderServiceCompleted;

  /// Permission declined (REM-FR-06)
  ///
  /// In he, this message translates to:
  /// **'ההתראות כבויות. התזכורות מוצגות כאן באפליקציה, אך התראות מחוץ לאפליקציה עשויות לא להגיע.'**
  String get notificationsOffBanner;

  /// Permission not asked yet (D6)
  ///
  /// In he, this message translates to:
  /// **'אפשר לקבל התראה יום לפני ובמועד, בשעה 09:00.'**
  String get notificationsAskBanner;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'אישור התראות'**
  String get notificationsAllow;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'פתיחת הגדרות ההתראות'**
  String get notificationsOpenSettings;

  /// Explanation before the system dialog (D6)
  ///
  /// In he, this message translates to:
  /// **'לקבל התראות על תזכורות?'**
  String get notificationsPromptTitle;

  /// Explanation before the system dialog (D6)
  ///
  /// In he, this message translates to:
  /// **'CarCare ישלח התראה יום לפני ובמועד, בשעה 09:00. אפשר לשנות זאת בכל עת בהגדרות המכשיר. גם בלי התראות, התזכורות מוצגות באפליקציה.'**
  String get notificationsPromptBody;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'המשך'**
  String get notificationsPromptAllow;

  /// Button
  ///
  /// In he, this message translates to:
  /// **'לא עכשיו'**
  String get notificationsPromptLater;

  /// REM-AC-04
  ///
  /// In he, this message translates to:
  /// **'התזכורת נשמרה. ההתראות כבויות, ולכן ההתראה עשויה לא להגיע; התזכורת מוצגת באפליקציה.'**
  String get notificationsDeniedSaved;

  /// Dashboard reminders (REM-FR-09)
  ///
  /// In he, this message translates to:
  /// **'אין תזכורות קרובות לרכב זה.'**
  String get dashboardRemindersEmpty;

  /// Android notification channel name
  ///
  /// In he, this message translates to:
  /// **'תזכורות'**
  String get notificationChannelName;

  /// Android notification channel description
  ///
  /// In he, this message translates to:
  /// **'תזכורות ביטוח, רישוי וטיפולים'**
  String get notificationChannelDescription;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'הביטוח מסתיים מחר'**
  String get notificationInsuranceTomorrow;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'הביטוח מסתיים היום'**
  String get notificationInsuranceToday;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'רישיון הרכב מסתיים מחר'**
  String get notificationLicenseTomorrow;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'רישיון הרכב מסתיים היום'**
  String get notificationLicenseToday;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'טיפול תקופתי מתוכנן למחר'**
  String get notificationServiceTomorrow;

  /// Notification title
  ///
  /// In he, this message translates to:
  /// **'טיפול תקופתי מתוכנן להיום'**
  String get notificationServiceToday;

  /// Notification body (no plate, NFR-05)
  ///
  /// In he, this message translates to:
  /// **'{vehicle} · הקישו לפתיחת התזכורת'**
  String notificationBody(String vehicle);

  /// Debug test switch (D9)
  ///
  /// In he, this message translates to:
  /// **'התראת בדיקה {number}'**
  String notificationTestTitle(int number);

  /// Debug test switch (D9)
  ///
  /// In he, this message translates to:
  /// **'תוזמנה לשעה {time}'**
  String notificationTestBody(String time);

  /// Debug menu (D9)
  ///
  /// In he, this message translates to:
  /// **'בדיקה: התראה עכשיו'**
  String get remindersDebugNotifyNow;

  /// Debug menu (D9, G5)
  ///
  /// In he, this message translates to:
  /// **'בדיקה: 10 התראות, אחת לדקה'**
  String get remindersDebugSchedule;

  /// Debug snack bar
  ///
  /// In he, this message translates to:
  /// **'תוזמנו 10 התראות בדיקה, הראשונה בשעה {time}'**
  String remindersDebugScheduled(String time);

  /// Overflow menu tooltip
  ///
  /// In he, this message translates to:
  /// **'פעולות נוספות'**
  String get remindersMoreActions;

  /// Debug menu (D9, G5): same scheduling as real reminders, hours ahead
  ///
  /// In he, this message translates to:
  /// **'בדיקה: 10 התראות מחר, 09:00–09:09'**
  String get remindersDebugScheduleNineAm;

  /// Exact alarms explanation title
  ///
  /// In he, this message translates to:
  /// **'לקבל את התזכורות בדיוק בשעה 09:00?'**
  String get exactAlarmsPromptTitle;

  /// Exact alarms explanation, before the system 'Alarms & reminders' screen
  ///
  /// In he, this message translates to:
  /// **'כדי שהתראות התזכורת יגיעו בזמן, יש לאפשר ל-CarCare להגדיר שעונים מעוררים ותזכורות. במסך הבא יש להפעיל את ההרשאה ולחזור לאפליקציה. בלי ההרשאה, Android עלול להציג תזכורות באיחור של עד שעה.'**
  String get exactAlarmsPromptBody;

  /// Exact alarms explanation: continue to the system screen
  ///
  /// In he, this message translates to:
  /// **'לפתיחת ההגדרות'**
  String get exactAlarmsPromptAllow;

  /// SCR-09 banner: notifications allowed, exact alarms not
  ///
  /// In he, this message translates to:
  /// **'התזכורות עלולות להגיע באיחור של עד שעה. כדי לקבל אותן בדיוק בשעה 09:00, יש לאפשר שעונים מעוררים ותזכורות.'**
  String get exactAlarmsBanner;

  /// SCR-09 exact alarms banner action
  ///
  /// In he, this message translates to:
  /// **'לאפשר תזמון מדויק'**
  String get exactAlarmsAllow;

  /// Debug menu (D9): notification tap test
  ///
  /// In he, this message translates to:
  /// **'בדיקה: התראה שפותחת תזכורת, בעוד דקה'**
  String get remindersDebugTapTest;

  /// Debug menu (D9): removes test notifications
  ///
  /// In he, this message translates to:
  /// **'בדיקה: הסרת התראות הבדיקה'**
  String get remindersDebugClear;

  /// No description provided for @accountSettingsTitle.
  ///
  /// In he, this message translates to:
  /// **'הגדרות חשבון'**
  String get accountSettingsTitle;

  /// No description provided for @accountProfileSection.
  ///
  /// In he, this message translates to:
  /// **'פרופיל'**
  String get accountProfileSection;

  /// No description provided for @accountEmailLabel.
  ///
  /// In he, this message translates to:
  /// **'דוא״ל'**
  String get accountEmailLabel;

  /// No description provided for @accountDisplayNameLabel.
  ///
  /// In he, this message translates to:
  /// **'שם תצוגה'**
  String get accountDisplayNameLabel;

  /// No description provided for @accountDisplayNameHint.
  ///
  /// In he, this message translates to:
  /// **'איך האפליקציה תפנה אליך'**
  String get accountDisplayNameHint;

  /// No description provided for @accountDisplayNameTooLong.
  ///
  /// In he, this message translates to:
  /// **'עד 50 תווים'**
  String get accountDisplayNameTooLong;

  /// No description provided for @accountDisplayNameSave.
  ///
  /// In he, this message translates to:
  /// **'שמירת השם'**
  String get accountDisplayNameSave;

  /// No description provided for @accountDisplayNameSaved.
  ///
  /// In he, this message translates to:
  /// **'השם נשמר'**
  String get accountDisplayNameSaved;

  /// No description provided for @accountDisplayNameSaveFailed.
  ///
  /// In he, this message translates to:
  /// **'השם לא נשמר. כדאי לבדוק את החיבור ולנסות שוב.'**
  String get accountDisplayNameSaveFailed;

  /// No description provided for @accountPreferencesSection.
  ///
  /// In he, this message translates to:
  /// **'העדפות'**
  String get accountPreferencesSection;

  /// No description provided for @accountLanguageLabel.
  ///
  /// In he, this message translates to:
  /// **'שפה'**
  String get accountLanguageLabel;

  /// No description provided for @accountNotificationsLabel.
  ///
  /// In he, this message translates to:
  /// **'התראות'**
  String get accountNotificationsLabel;

  /// No description provided for @accountNotificationsGranted.
  ///
  /// In he, this message translates to:
  /// **'מותרות'**
  String get accountNotificationsGranted;

  /// No description provided for @accountNotificationsNotRequested.
  ///
  /// In he, this message translates to:
  /// **'טרם התבקשה הרשאה'**
  String get accountNotificationsNotRequested;

  /// No description provided for @accountNotificationsDenied.
  ///
  /// In he, this message translates to:
  /// **'חסומות: התזכורות יוצגו רק באפליקציה'**
  String get accountNotificationsDenied;

  /// No description provided for @accountNotificationsUnavailable.
  ///
  /// In he, this message translates to:
  /// **'לא זמינות במכשיר זה'**
  String get accountNotificationsUnavailable;

  /// No description provided for @accountNotificationsOpenSettings.
  ///
  /// In he, this message translates to:
  /// **'פתיחת ההגדרות'**
  String get accountNotificationsOpenSettings;

  /// No description provided for @accountDangerSection.
  ///
  /// In he, this message translates to:
  /// **'מחיקת חשבון'**
  String get accountDangerSection;

  /// No description provided for @accountDeleteButton.
  ///
  /// In he, this message translates to:
  /// **'מחיקת החשבון'**
  String get accountDeleteButton;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In he, this message translates to:
  /// **'למחוק את החשבון לצמיתות?'**
  String get accountDeleteTitle;

  /// No description provided for @accountDeleteBody.
  ///
  /// In he, this message translates to:
  /// **'החשבון וכל הנתונים שלו יימחקו מיד ולצמיתות: כל הרכבים (פעילים ובארכיון) עם רשומות הטיפול, התדלוקים, הטעינות, ההוצאות, התזכורות, החשבוניות, התמונות והקבצים, וההגדרות שלך. אי אפשר לבטל את הפעולה. גיבויים נמחקים לפי מדיניות ספק הענן.\n\nיש להזין את הסיסמה לאישור.'**
  String get accountDeleteBody;

  /// No description provided for @accountDeletePasswordLabel.
  ///
  /// In he, this message translates to:
  /// **'סיסמה'**
  String get accountDeletePasswordLabel;

  /// No description provided for @accountDeleteConfirm.
  ///
  /// In he, this message translates to:
  /// **'מחיקה לצמיתות'**
  String get accountDeleteConfirm;

  /// No description provided for @accountDeleteCancel.
  ///
  /// In he, this message translates to:
  /// **'ביטול'**
  String get accountDeleteCancel;

  /// No description provided for @accountDeleteWrongPassword.
  ///
  /// In he, this message translates to:
  /// **'הסיסמה שגויה. דבר לא נמחק.'**
  String get accountDeleteWrongPassword;

  /// No description provided for @accountDeleteNetwork.
  ///
  /// In he, this message translates to:
  /// **'אין חיבור. החשבון לא נמחק, אך ייתכן שחלק מהנתונים כבר נמחקו. כדאי לבדוק את החיבור ולנסות שוב.'**
  String get accountDeleteNetwork;

  /// No description provided for @accountDeleteFailed.
  ///
  /// In he, this message translates to:
  /// **'לא ניתן היה למחוק את החשבון. ייתכן שחלק מהנתונים כבר נמחקו. כדאי לנסות שוב מאוחר יותר.'**
  String get accountDeleteFailed;

  /// No description provided for @accountDeleted.
  ///
  /// In he, this message translates to:
  /// **'החשבון וכל הנתונים שלו נמחקו.'**
  String get accountDeleted;

  /// Electricity consumption with unit
  ///
  /// In he, this message translates to:
  /// **'{value} קוט״ש/100 ק״מ'**
  String kwhPer100KmValue(String value);

  /// Energy cost per 100 km
  ///
  /// In he, this message translates to:
  /// **'{value} ל-100 ק״מ'**
  String costPer100KmValue(String value);

  /// Electricity price with unit
  ///
  /// In he, this message translates to:
  /// **'{value} לקוט״ש'**
  String tariffValue(String value);

  /// Data failure: a new refuel or charge that the vehicle type does not allow
  ///
  /// In he, this message translates to:
  /// **'הרשומה לא מתאימה לסוג הרכב. ייתכן שסוג הרכב שונה במכשיר אחר.'**
  String get dataErrorVehicleType;

  /// SCR-08 title for an electric vehicle
  ///
  /// In he, this message translates to:
  /// **'יומן טעינות'**
  String get chargingLogTitle;

  /// SCR-08 title for a plug-in hybrid
  ///
  /// In he, this message translates to:
  /// **'יומן תדלוקים וטעינות'**
  String get fuelAndChargingLogTitle;

  /// Add a charge
  ///
  /// In he, this message translates to:
  /// **'הוספת טעינה'**
  String get chargingAdd;

  /// Charging form title (edit)
  ///
  /// In he, this message translates to:
  /// **'עריכת טעינה'**
  String get chargingFormEditTitle;

  /// Refuel and charging form field
  ///
  /// In he, this message translates to:
  /// **'שעה'**
  String get recordTimeLabel;

  /// Charging form field
  ///
  /// In he, this message translates to:
  /// **'אנרגיה שנטענה (קוט״ש)'**
  String get chargingEnergyLabel;

  /// Charging form field
  ///
  /// In he, this message translates to:
  /// **'מקום הטעינה'**
  String get chargingLocationLabel;

  /// Charging location
  ///
  /// In he, this message translates to:
  /// **'בית'**
  String get chargingLocationHome;

  /// Charging location
  ///
  /// In he, this message translates to:
  /// **'עמדה ציבורית'**
  String get chargingLocationPublic;

  /// Charging location
  ///
  /// In he, this message translates to:
  /// **'אחר'**
  String get chargingLocationOther;

  /// Charging form field
  ///
  /// In he, this message translates to:
  /// **'קילומטראז׳ בעת הטעינה (ק״מ)'**
  String get chargingOdometerLabel;

  /// Charging form field
  ///
  /// In he, this message translates to:
  /// **'סוללה לפני הטעינה (%)'**
  String get chargingBatteryBeforeLabel;

  /// Charging form field
  ///
  /// In he, this message translates to:
  /// **'סוללה אחרי הטעינה (%)'**
  String get chargingBatteryAfterLabel;

  /// Hint of the amount field
  ///
  /// In he, this message translates to:
  /// **'בטעינה חינם יש להזין 0'**
  String get chargingAmountHint;

  /// Refuel and charging form error
  ///
  /// In he, this message translates to:
  /// **'השעה לא יכולה להיות בעתיד'**
  String get recordTimeInFuture;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את האנרגיה שנטענה'**
  String get chargingEnergyRequired;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש להזין מספר, למשל 40 או 40.5'**
  String get chargingEnergyInvalid;

  /// Charging form error (FUEL-FR-13)
  ///
  /// In he, this message translates to:
  /// **'האנרגיה חייבת להיות גדולה מאפס'**
  String get chargingEnergyNotPositive;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש להזין עד 1,000 קוט״ש'**
  String get chargingEnergyTooLarge;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש לבחור את מקום הטעינה'**
  String get chargingLocationRequired;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את הסכום ששולם, או 0 לטעינה חינם'**
  String get chargingAmountRequired;

  /// Charging form error (FUEL-FR-16)
  ///
  /// In he, this message translates to:
  /// **'הסכום לא יכול להיות שלילי'**
  String get chargingAmountNegative;

  /// Charging form error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את אחוז הסוללה'**
  String get chargingBatteryRequired;

  /// Charging form error (FUEL-FR-13)
  ///
  /// In he, this message translates to:
  /// **'יש להזין מספר שלם מ-0 עד 100'**
  String get chargingBatteryInvalid;

  /// Charging form error (FUEL-FR-13)
  ///
  /// In he, this message translates to:
  /// **'האחוז אחרי הטעינה חייב להיות גבוה מהאחוז לפניה'**
  String get chargingBatteryNotHigher;

  /// Calculated cost of a home charge
  ///
  /// In he, this message translates to:
  /// **'עלות הטעינה'**
  String get chargingCostTitle;

  /// No energy entered yet
  ///
  /// In he, this message translates to:
  /// **'העלות תחושב אחרי הזנת האנרגיה.'**
  String get chargingCostPending;

  /// How the home cost is calculated
  ///
  /// In he, this message translates to:
  /// **'{energy} × {tariff}'**
  String chargingCostFormula(String energy, String tariff);

  /// Editing a home charge keeps its original tariff (FUEL-AC-21)
  ///
  /// In he, this message translates to:
  /// **'לפי התעריף שנשמר עם הטעינה הזו.'**
  String get chargingRecordTariffNote;

  /// Home charge without a tariff (FUEL-FR-15)
  ///
  /// In he, this message translates to:
  /// **'לא הוגדר תעריף חשמל ביתי. אפשר להגדיר אותו פעם אחת כדי שעלות הטעינות בבית תחושב, או להזין סכום לטעינה הזו.'**
  String get chargingNoTariff;

  /// Charging form error (FUEL-FR-15)
  ///
  /// In he, this message translates to:
  /// **'יש להגדיר תעריף או להזין סכום'**
  String get chargingTariffNeeded;

  /// Screen-reader label
  ///
  /// In he, this message translates to:
  /// **'טוען את תעריף החשמל'**
  String get chargingTariffLoading;

  /// The tariff could not be read
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את תעריף החשמל הביתי. אפשר לנסות שוב או להזין סכום.'**
  String get chargingTariffLoadFailed;

  /// Opens the tariff dialog from the charging form
  ///
  /// In he, this message translates to:
  /// **'הגדרת תעריף'**
  String get chargingSetTariff;

  /// Enter the cost of a home charge by hand
  ///
  /// In he, this message translates to:
  /// **'הזנת סכום'**
  String get chargingEnterAmount;

  /// Result message
  ///
  /// In he, this message translates to:
  /// **'הטעינה נשמרה'**
  String get chargingSaved;

  /// Result message
  ///
  /// In he, this message translates to:
  /// **'הטעינה נמחקה'**
  String get chargingDeleted;

  /// Delete dialog title
  ///
  /// In he, this message translates to:
  /// **'למחוק את הטעינה?'**
  String get chargingDeleteTitle;

  /// Delete dialog of a refuel or charge
  ///
  /// In he, this message translates to:
  /// **'{kind, select, refuel{התדלוק יימחק} other{הטעינה תימחק}} לצמיתות. {effect, select, consumption{הצריכה וסיכום ההוצאות יחושבו מחדש.} cost{העלות ל-100 ק״מ וסיכום ההוצאות יחושבו מחדש.} other{סיכום ההוצאות יחושב מחדש.}}'**
  String energyDeleteBody(String kind, String effect);

  /// Odometer lower than the previous refuel or charge
  ///
  /// In he, this message translates to:
  /// **'נמוך מהרשומה הקודמת'**
  String get energyDecreaseTitle;

  /// FUEL-FR-14, FR-19
  ///
  /// In he, this message translates to:
  /// **'הקילומטראז׳ שהוזן ({odometer}) נמוך מזה של {previousKind, select, refuel{התדלוק הקודם} other{הטעינה הקודמת}} ({previous} ב-{date}). אפשר לתקן אותו, או לאשר שהוא נכון. {effect, select, consumption{רשומה שאושרה כך לא תשמש לחישוב הצריכה.} cost{אם הוא יאושר, העלות ל-100 ק״מ תחושב מהרשומה הזו והלאה.} other{}}'**
  String energyDecreaseBody(
    String odometer,
    String previousKind,
    String previous,
    String date,
    String effect,
  );

  /// List and tab title
  ///
  /// In he, this message translates to:
  /// **'טעינות'**
  String get chargingHistoryTitle;

  /// Empty state
  ///
  /// In he, this message translates to:
  /// **'אין עדיין טעינות'**
  String get chargingEmptyTitle;

  /// Empty state, electric vehicle
  ///
  /// In he, this message translates to:
  /// **'כדאי לרשום כל טעינה כדי לעקוב אחרי צריכת החשמל והעלויות.'**
  String get chargingEmptyBody;

  /// Empty state, archived vehicle
  ///
  /// In he, this message translates to:
  /// **'לא נרשמו טעינות לרכב הזה.'**
  String get chargingEmptyArchivedBody;

  /// Empty state, plug-in hybrid
  ///
  /// In he, this message translates to:
  /// **'כדאי לרשום כל תדלוק וכל טעינה כדי לראות את עלות האנרגיה ל-100 ק״מ.'**
  String get energyEmptyBody;

  /// Battery level before and after a charge
  ///
  /// In he, this message translates to:
  /// **'סוללה מ-{before}% ל-{after}%'**
  String chargingBatteryRange(String before, String after);

  /// Card title
  ///
  /// In he, this message translates to:
  /// **'צריכת חשמל'**
  String get electricConsumptionTitle;

  /// FUEL-FR-18
  ///
  /// In he, this message translates to:
  /// **'הצריכה מחושבת בין שתי טעינות עוקבות, לפי אחוזי הסוללה והקילומטראז׳.'**
  String get electricNotEnoughDataBody;

  /// FUEL-FR-18
  ///
  /// In he, this message translates to:
  /// **'חסרה קיבולת הסוללה'**
  String get electricNoCapacityTitle;

  /// FUEL-FR-18
  ///
  /// In he, this message translates to:
  /// **'כדי לחשב את צריכת החשמל, יש להוסיף את קיבולת הסוללה לפרטי הרכב.'**
  String get electricNoCapacityBody;

  /// Opens the vehicle form
  ///
  /// In he, this message translates to:
  /// **'הוספת קיבולת סוללה'**
  String get electricAddCapacity;

  /// Card title, plug-in hybrid
  ///
  /// In he, this message translates to:
  /// **'עלות אנרגיה'**
  String get energyCostTitle;

  /// The energy cost is an estimate (FUEL-FR-19)
  ///
  /// In he, this message translates to:
  /// **'הערכה'**
  String get energyCostEstimate;

  /// FUEL-FR-19
  ///
  /// In he, this message translates to:
  /// **'מחושב מהתדלוקים והטעינות יחד. ברכב פלאג-אין אי אפשר לחשב צריכת דלק וצריכת חשמל בנפרד.'**
  String get energyCostNote;

  /// FUEL-FR-19
  ///
  /// In he, this message translates to:
  /// **'העלות ל-100 ק״מ מחושבת משני תדלוקים או טעינות לפחות, בקילומטראז׳ שונה.'**
  String get energyCostNotEnoughBody;

  /// A confirmed lower odometer starts a new range
  ///
  /// In he, this message translates to:
  /// **'חישוב העלות מתחיל כאן: קילומטראז׳ נמוך מהקודם'**
  String get energyRangeStart;

  /// Expense category
  ///
  /// In he, this message translates to:
  /// **'טעינה'**
  String get expenseCategoryCharging;

  /// Cost source
  ///
  /// In he, this message translates to:
  /// **'יומן טעינות'**
  String get expensesSourceCharging;

  /// Avoids double counting (EXP-FR-07)
  ///
  /// In he, this message translates to:
  /// **'טעינות מיומן הטעינות נכללות בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות טעינה שלא נרשמו שם, כדי שלא ייספרו פעמיים.'**
  String get expenseAutoChargingNote;

  /// Plug-in hybrid: no fuel consumption
  ///
  /// In he, this message translates to:
  /// **'יש לכבות בתדלוק חלקי.'**
  String get fuelFullTankHintPlugIn;

  /// SCR-13 row and dialog title
  ///
  /// In he, this message translates to:
  /// **'תעריף חשמל ביתי'**
  String get homeTariffLabel;

  /// SCR-13
  ///
  /// In he, this message translates to:
  /// **'לא הוגדר. משמש לחישוב עלות הטעינה בבית.'**
  String get homeTariffNotSet;

  /// SCR-13
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את התעריף. אפשר ללחוץ כדי לנסות שוב.'**
  String get homeTariffLoadFailed;

  /// Tariff dialog field
  ///
  /// In he, this message translates to:
  /// **'מחיר לקוט״ש (₪)'**
  String get homeTariffFieldLabel;

  /// Tariff dialog (FUEL-AC-21)
  ///
  /// In he, this message translates to:
  /// **'כפי שמופיע בחשבון החשמל. טעינות שכבר נרשמו שומרות על העלות שלהן.'**
  String get homeTariffHint;

  /// Tariff error
  ///
  /// In he, this message translates to:
  /// **'יש להזין את המחיר לקוט״ש'**
  String get homeTariffRequired;

  /// Tariff error
  ///
  /// In he, this message translates to:
  /// **'יש להזין מחיר, למשל 0.64'**
  String get homeTariffInvalid;

  /// Tariff error
  ///
  /// In he, this message translates to:
  /// **'אפשר לכל היותר 4 ספרות אחרי הנקודה'**
  String get homeTariffTooManyDecimals;

  /// Tariff error
  ///
  /// In he, this message translates to:
  /// **'המחיר חייב להיות גדול מאפס'**
  String get homeTariffNotPositive;

  /// Tariff error
  ///
  /// In he, this message translates to:
  /// **'יש להזין מחיר של עד 10 ₪'**
  String get homeTariffTooLarge;

  /// Tariff dialog
  ///
  /// In he, this message translates to:
  /// **'הסרת התעריף'**
  String get homeTariffRemove;

  /// Result message
  ///
  /// In he, this message translates to:
  /// **'התעריף נשמר'**
  String get homeTariffSaved;

  /// Result message
  ///
  /// In he, this message translates to:
  /// **'התעריף הוסר'**
  String get homeTariffRemoved;

  /// Tariff dialog failure
  ///
  /// In he, this message translates to:
  /// **'התעריף לא נשמר. {reason}'**
  String homeTariffSaveFailed(String reason);

  /// The answer also used the electricity totals
  ///
  /// In he, this message translates to:
  /// **'סיכום טעינות'**
  String get assistantBasisCharging;

  /// Bottom bar: Home (SCR-02). Icon tooltip and screen-reader label.
  ///
  /// In he, this message translates to:
  /// **'בית'**
  String get navHome;

  /// Bottom bar: the selected vehicle and its records.
  ///
  /// In he, this message translates to:
  /// **'הרכב שלי'**
  String get navMyCar;

  /// Bottom bar: opens the list of records to add.
  ///
  /// In he, this message translates to:
  /// **'הוספת רשומה'**
  String get navAdd;

  /// Bottom bar and page title: services that help the driver.
  ///
  /// In he, this message translates to:
  /// **'שירותים'**
  String get navServices;

  /// Bottom bar: account settings (SCR-13).
  ///
  /// In he, this message translates to:
  /// **'החשבון שלי'**
  String get navAccount;

  /// Title of the vehicle list opened from the app bar (GAR-FR-04).
  ///
  /// In he, this message translates to:
  /// **'בחירת רכב'**
  String get vehicleSwitcherTitle;

  /// Screen-reader label of the vehicle name in the app bar.
  ///
  /// In he, this message translates to:
  /// **'הרכב הנבחר: {name}. החלפת רכב'**
  String vehicleSwitcherLabel(String name);

  /// Title of the Add list; names the vehicle the record is saved for.
  ///
  /// In he, this message translates to:
  /// **'רישום עבור {name}'**
  String addRecordFor(String name);

  /// Add list without an active vehicle.
  ///
  /// In he, this message translates to:
  /// **'כדי להוסיף רשומה, צריך קודם להוסיף רכב.'**
  String get addRecordNoVehicle;

  /// One-tap refuel on Home (FUEL-FR-08).
  ///
  /// In he, this message translates to:
  /// **'תדלקתי'**
  String get dashboardRefuelled;

  /// One-tap charging on Home (FUEL-FR-08).
  ///
  /// In he, this message translates to:
  /// **'טענתי'**
  String get dashboardCharged;

  /// Shown when an AI service is not part of the build.
  ///
  /// In he, this message translates to:
  /// **'השירות אינו זמין בגרסה זו. שאר האפליקציה פועלת כרגיל.'**
  String get serviceUnavailable;

  /// Account settings: light, dark or system appearance.
  ///
  /// In he, this message translates to:
  /// **'מראה'**
  String get accountAppearanceLabel;

  /// Garage Finder: tile in Services and page title (GRF-FR-01).
  ///
  /// In he, this message translates to:
  /// **'מוסכים ומכוני רישוי'**
  String get finderTitle;

  /// Switch: authorised garages (GRF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'מוסכים'**
  String get finderKindGarages;

  /// Switch: vehicle test centres (GRF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'מכוני רישוי'**
  String get finderKindTestCentres;

  /// Type of one business on its details page.
  ///
  /// In he, this message translates to:
  /// **'מוסך מורשה'**
  String get finderKindGarage;

  /// Type of one business on its details page.
  ///
  /// In he, this message translates to:
  /// **'מכון רישוי'**
  String get finderKindTestCentre;

  /// Sorts by distance from the user (GRF-FR-03).
  ///
  /// In he, this message translates to:
  /// **'קרוב אליי'**
  String get finderNearMe;

  /// Screen-reader label of the area selector.
  ///
  /// In he, this message translates to:
  /// **'אזור החיפוש: {place}. שינוי'**
  String finderPlaceLabel(String place);

  /// Opens the list of towns (GRF-FR-04).
  ///
  /// In he, this message translates to:
  /// **'בחירת יישוב'**
  String get finderChooseTown;

  /// Action when nothing was found (GRF-FR-14).
  ///
  /// In he, this message translates to:
  /// **'בחירת יישוב אחר'**
  String get finderOtherTown;

  /// Search field above the list of towns. Town names are in Hebrew.
  ///
  /// In he, this message translates to:
  /// **'חיפוש יישוב'**
  String get finderTownSearch;

  /// Empty town search.
  ///
  /// In he, this message translates to:
  /// **'לא נמצא יישוב בשם הזה.'**
  String get finderTownNone;

  /// Screen-reader label of the repair filter (GRF-FR-06).
  ///
  /// In he, this message translates to:
  /// **'סינון לפי סוג תיקון'**
  String get finderFilterLabel;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'מכונאות'**
  String get finderGroupMechanics;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'חשמל רכב'**
  String get finderGroupElectrics;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'פחחות וצבע'**
  String get finderGroupBody;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'צמיגים'**
  String get finderGroupTyres;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'מתלים ובלמים'**
  String get finderGroupSuspension;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'מיזוג אוויר'**
  String get finderGroupAirConditioning;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'היברידי וחשמלי'**
  String get finderGroupHybrid;

  /// Repair group.
  ///
  /// In he, this message translates to:
  /// **'בדיקות רכב'**
  String get finderGroupChecks;

  /// Approximate distance (GRF-FR-03).
  ///
  /// In he, this message translates to:
  /// **'כ-{km} ק\"מ, לפי מרכז היישוב'**
  String finderDistance(String km);

  /// Approximate distance below one kilometre.
  ///
  /// In he, this message translates to:
  /// **'פחות מ-1 ק\"מ, לפי מרכז היישוב'**
  String get finderDistanceUnderOne;

  /// Source and date of the bundled data (GRF-FR-02).
  ///
  /// In he, this message translates to:
  /// **'מקור: משרד התחבורה והבטיחות בדרכים, data.gov.il. הנתונים נכונים ל-{date}. מרכזי היישובים: © OpenStreetMap contributors.'**
  String finderSource(String date);

  /// Screen-reader label while the list or the location loads.
  ///
  /// In he, this message translates to:
  /// **'טוען מוסכים'**
  String get finderLoading;

  /// The bundled file could not be read.
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לקרוא את רשימת המוסכים.'**
  String get finderLoadFailed;

  /// Explanation before the system asks for permission (main PRD §12).
  ///
  /// In he, this message translates to:
  /// **'כדי להציג את המוסכים הקרובים אליך, נדרש המיקום המשוער של המכשיר. הוא משמש לחישוב המרחק במכשיר בלבד, ולא נשמר ולא נשלח.'**
  String get finderLocationWhy;

  /// Continues to the system's permission question.
  ///
  /// In he, this message translates to:
  /// **'שיתוף מיקום'**
  String get finderLocationAllow;

  /// Permission denied (GRF-FR-05).
  ///
  /// In he, this message translates to:
  /// **'אין הרשאת מיקום. המיקום נדרש רק כדי להציג את המוסכים הקרובים אליך. אפשר לבחור יישוב מהרשימה, או לאשר את המיקום בהגדרות.'**
  String get finderLocationDenied;

  /// Location services are off (GRF-FR-05).
  ///
  /// In he, this message translates to:
  /// **'המיקום כבוי במכשיר. הוא נדרש רק כדי להציג את המוסכים הקרובים אליך. אפשר לבחור יישוב מהרשימה, או להפעיל את המיקום בהגדרות.'**
  String get finderLocationOff;

  /// Opens the device settings.
  ///
  /// In he, this message translates to:
  /// **'פתיחת ההגדרות'**
  String get finderOpenSettings;

  /// No location within 15 seconds (GRF-FR-05).
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לאתר את המיקום. אפשר לנסות שוב או לבחור יישוב.'**
  String get finderLocationTimeout;

  /// Nothing matches (GRF-FR-14).
  ///
  /// In he, this message translates to:
  /// **'לא נמצאו תוצאות'**
  String get finderEmptyTitle;

  /// Reason: the filter.
  ///
  /// In he, this message translates to:
  /// **'אין ביישוב {town} מוסך שמורשה לסוגי התיקון שנבחרו.'**
  String finderEmptyFiltered(String town);

  /// Reason: the town.
  ///
  /// In he, this message translates to:
  /// **'אין ברשימה מוסך ביישוב {town}.'**
  String finderEmptyGarages(String town);

  /// Reason: the town.
  ///
  /// In he, this message translates to:
  /// **'אין ברשימה מכון רישוי ביישוב {town}.'**
  String finderEmptyTestCentres(String town);

  /// Removes the repair filter (GRF-FR-14).
  ///
  /// In he, this message translates to:
  /// **'ניקוי הסינון'**
  String get finderClearFilter;

  /// Details page.
  ///
  /// In he, this message translates to:
  /// **'כתובת'**
  String get finderAddress;

  /// Details page.
  ///
  /// In he, this message translates to:
  /// **'טלפון'**
  String get finderPhone;

  /// Shown instead of the call button (GRF-FR-10).
  ///
  /// In he, this message translates to:
  /// **'אין מספר טלפון'**
  String get finderNoPhone;

  /// Details page.
  ///
  /// In he, this message translates to:
  /// **'סוגי תיקון מורשים'**
  String get finderServices;

  /// Details page note (GRF-FR-09).
  ///
  /// In he, this message translates to:
  /// **'שעות הפתיחה והדירוגים אינם במאגר. מומלץ להתקשר לפני הנסיעה.'**
  String get finderCallFirst;

  /// Opens the dialer (GRF-FR-10).
  ///
  /// In he, this message translates to:
  /// **'חיוג'**
  String get finderDial;

  /// Opens the choice of a navigation app (GRF-FR-11).
  ///
  /// In he, this message translates to:
  /// **'ניווט'**
  String get finderNavigate;

  /// Title of the choice between Waze and Google Maps.
  ///
  /// In he, this message translates to:
  /// **'ניווט באמצעות'**
  String get finderNavigateWith;

  /// Searches the business in Google Maps (GRF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'הצגה ב-Google Maps'**
  String get finderOpenMaps;

  /// No internet (GRF-FR-11, GRF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'נדרש חיבור לאינטרנט כדי לפתוח ניווט או מפות.'**
  String get finderOffline;

  /// Another app could not be opened.
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לפתוח את האפליקציה. הכתובת והטלפון מופיעים במסך.'**
  String get finderOpenFailed;

  /// Home button that saves the parking spot (FMC-FR-01, FR-02).
  ///
  /// In he, this message translates to:
  /// **'חניתי כאן'**
  String get parkingParkedHere;

  /// Screen-reader text while the location is read (FMC §8.3).
  ///
  /// In he, this message translates to:
  /// **'מאתרים את המיקום…'**
  String get parkingLocating;

  /// Screen-reader text while the parking is saved (FMC §8.3).
  ///
  /// In he, this message translates to:
  /// **'שומרים את החניה…'**
  String get parkingSaving;

  /// Screen-reader text while the saved parking loads.
  ///
  /// In he, this message translates to:
  /// **'טוענים את החניה…'**
  String get parkingLoading;

  /// Short confirmation after the server confirmed the save (FMC §8.3).
  ///
  /// In he, this message translates to:
  /// **'החניה נשמרה'**
  String get parkingSaved;

  /// A change reported as failed reached the server later.
  ///
  /// In he, this message translates to:
  /// **'השינוי האחרון בחניה נשמר בכל זאת.'**
  String get parkingSavedLate;

  /// Nothing was saved (FMC-FR-11). reason: the data error message.
  ///
  /// In he, this message translates to:
  /// **'החניה לא נשמרה. {reason}'**
  String parkingSaveFailed(String reason);

  /// The saved parking cannot be shown without a connection (FMC-FR-11). reason: the data error message.
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו להציג את החניה. {reason}'**
  String parkingLoadFailed(String reason);

  /// Title of the Home card of the saved parking (FMC-FR-08).
  ///
  /// In he, this message translates to:
  /// **'הרכב חונה'**
  String get parkingCardTitle;

  /// Screen-reader hint of the parking card (opens FMC-SCR-01).
  ///
  /// In he, this message translates to:
  /// **'פתיחת פרטי החניה'**
  String get parkingCardOpen;

  /// Time left until the parking ends (FMC-FR-08). time: e.g. '1 שע׳ 20 דק׳'.
  ///
  /// In he, this message translates to:
  /// **'נותרו {time}'**
  String parkingTimeLeft(String time);

  /// The parking end time. time: a time, or a date and time on another day.
  ///
  /// In he, this message translates to:
  /// **'עד {time}'**
  String parkingEndsAt(String time);

  /// A duration of hours and minutes.
  ///
  /// In he, this message translates to:
  /// **'{hours} שע׳ {minutes} דק׳'**
  String parkingDurationHoursMinutes(int hours, int minutes);

  /// A duration in minutes.
  ///
  /// In he, this message translates to:
  /// **'{minutes} דק׳'**
  String parkingDurationMinutes(int minutes);

  /// The end time has passed; shown until Found (FMC-FR-08, FMC-AC-14).
  ///
  /// In he, this message translates to:
  /// **'זמן החניה הסתיים'**
  String get parkingTimeEnded;

  /// Title of the location and note sheet (FMC-FR-04).
  ///
  /// In he, this message translates to:
  /// **'שמירת מקום החניה'**
  String get parkingSheetTitle;

  /// Explanation before the system asks for location (FMC §9.3).
  ///
  /// In he, this message translates to:
  /// **'כדי לשמור איפה החנית, נדרש מיקום המכשיר בזמן השימוש באפליקציה. המקום נשמר בחשבון שלך. הצגת המפה שולחת לספק המפות את האזור המוצג, וניווט ברגל מעביר ל-Google Maps את מיקום הרכב.'**
  String get parkingLocationWhy;

  /// Continues to the system's location question.
  ///
  /// In he, this message translates to:
  /// **'שיתוף מיקום'**
  String get parkingLocationAllow;

  /// Location declined (FMC-FR-04, FMC-AC-06).
  ///
  /// In he, this message translates to:
  /// **'אין הרשאת מיקום. אפשר לאשר אותה בהגדרות, או לשמור הערה בלבד.'**
  String get parkingLocationDenied;

  /// Location services off (FMC-FR-04).
  ///
  /// In he, this message translates to:
  /// **'המיקום כבוי במכשיר. אפשר להפעיל אותו בהגדרות, או לשמור הערה בלבד.'**
  String get parkingLocationOff;

  /// No location within 15 s (FMC-FR-04, FMC-AC-07).
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לאתר את המיקום תוך 15 שניות. אפשר לנסות שוב, או לשמור הערה בלבד.'**
  String get parkingLocationTimeout;

  /// Location read after returning from the settings.
  ///
  /// In he, this message translates to:
  /// **'המיקום אותר.'**
  String get parkingLocationFound;

  /// Saves the location read.
  ///
  /// In he, this message translates to:
  /// **'שמירת המיקום'**
  String get parkingSaveLocation;

  /// Opens the settings where location can be allowed or turned on.
  ///
  /// In he, this message translates to:
  /// **'פתיחת ההגדרות'**
  String get parkingOpenSettings;

  /// Heading of the note-only part of the sheet (FMC-FR-04).
  ///
  /// In he, this message translates to:
  /// **'או לשמור הערה בלבד'**
  String get parkingNoteOnlyTitle;

  /// Label of the parking note field (FMC-FR-05).
  ///
  /// In he, this message translates to:
  /// **'הערה'**
  String get parkingNoteLabel;

  /// Hint of the parking note field.
  ///
  /// In he, this message translates to:
  /// **'למשל: קומה מינוס 2, עמוד B14'**
  String get parkingNoteHint;

  /// A note-only parking needs a note (FMC-AC-06).
  ///
  /// In he, this message translates to:
  /// **'כדי לשמור חניה בלי מיקום, יש לכתוב הערה.'**
  String get parkingNoteRequired;

  /// FMC-FR-05, FMC-AC-08.
  ///
  /// In he, this message translates to:
  /// **'ההערה יכולה להכיל עד 100 תווים.'**
  String get parkingNoteTooLong;

  /// Saves the parking with a note and no location (FMC-FR-04).
  ///
  /// In he, this message translates to:
  /// **'שמירת הערה בלבד'**
  String get parkingSaveNoteOnly;

  /// Title of FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'איפה החניתי'**
  String get parkingDetailsTitle;

  /// Screen-reader label of the map (FMC-FR-09).
  ///
  /// In he, this message translates to:
  /// **'מפת האזור של הרכב'**
  String get parkingMapLabel;

  /// Required credit of the map data (FMC §9.2). Not translated.
  ///
  /// In he, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get parkingMapCredit;

  /// Screen-reader label of the car's marker.
  ///
  /// In he, this message translates to:
  /// **'הרכב שלך'**
  String get parkingMarkerCar;

  /// Screen-reader label of the user's marker; also the user's entry in the map legend.
  ///
  /// In he, this message translates to:
  /// **'המיקום שלך'**
  String get parkingMarkerYou;

  /// Map legend entry next to the car's pin on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'הרכב החונה'**
  String get parkingLegendCar;

  /// Accuracy worse than 50 m (FMC-FR-03, FMC-AC-05). Hebrew text from the PRD.
  ///
  /// In he, this message translates to:
  /// **'המיקום משוער, כדאי להוסיף הערה'**
  String get parkingApproximate;

  /// Distance between the user and the car (FMC-FR-09).
  ///
  /// In he, this message translates to:
  /// **'{distance} ממך בקו אווירי'**
  String parkingDistance(String distance);

  /// A distance under 1,000 m (FMC §8.4).
  ///
  /// In he, this message translates to:
  /// **'{meters} מ׳'**
  String parkingMeters(String meters);

  /// A distance from 1,000 m (FMC §8.4).
  ///
  /// In he, this message translates to:
  /// **'{km} ק״מ'**
  String parkingKilometers(String km);

  /// Location not asked yet on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'כדי להציג את המיקום שלך ואת המרחק לרכב, יש לשתף את המיקום.'**
  String get parkingYouExplain;

  /// Location declined on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'אין הרשאת מיקום, ולכן המיקום שלך והמרחק לא מוצגים. אפשר לאשר אותה בהגדרות.'**
  String get parkingYouDenied;

  /// Location services off on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'המיקום כבוי במכשיר, ולכן המיקום שלך והמרחק לא מוצגים.'**
  String get parkingYouOff;

  /// No user location within 15 s on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לאתר את המיקום שלך, ולכן המרחק לא מוצג.'**
  String get parkingYouTimeout;

  /// When the parking was saved. time: a time, or a date and time.
  ///
  /// In he, this message translates to:
  /// **'נשמרה {time}'**
  String parkingSavedAt(String time);

  /// Heading of the editable details.
  ///
  /// In he, this message translates to:
  /// **'פרטי החניה'**
  String get parkingDetailsSection;

  /// Label of the optional end time (FMC-FR-06).
  ///
  /// In he, this message translates to:
  /// **'שעת סיום'**
  String get parkingEndTimeLabel;

  /// No end time.
  ///
  /// In he, this message translates to:
  /// **'לא נקבעה'**
  String get parkingEndTimeNone;

  /// Adds an end time.
  ///
  /// In he, this message translates to:
  /// **'קביעת שעת סיום'**
  String get parkingSetEndTime;

  /// Changes the end date.
  ///
  /// In he, this message translates to:
  /// **'תאריך'**
  String get parkingEndDate;

  /// Changes the end time of day.
  ///
  /// In he, this message translates to:
  /// **'שעה'**
  String get parkingEndHour;

  /// Removes the end time and the reminder.
  ///
  /// In he, this message translates to:
  /// **'הסרת שעת הסיום'**
  String get parkingRemoveEndTime;

  /// A newly chosen end time in the past (FMC-AC-10).
  ///
  /// In he, this message translates to:
  /// **'שעת הסיום עברה. יש לבחור שעה מאוחרת יותר.'**
  String get parkingEndTimeInPast;

  /// Label of the reminder options (FMC-FR-06).
  ///
  /// In he, this message translates to:
  /// **'תזכורת לפני הסיום'**
  String get parkingReminderLabel;

  /// No reminder.
  ///
  /// In he, this message translates to:
  /// **'ללא'**
  String get parkingReminderNone;

  /// A reminder option.
  ///
  /// In he, this message translates to:
  /// **'{minutes} דק׳ לפני'**
  String parkingReminderOption(int minutes);

  /// Some options are disabled (FMC-FR-06).
  ///
  /// In he, this message translates to:
  /// **'תזכורת שמועדה כבר עבר אינה זמינה.'**
  String get parkingReminderPassedHint;

  /// A newly chosen reminder already due.
  ///
  /// In he, this message translates to:
  /// **'מועד התזכורת כבר עבר. אפשר לבחור תזכורת קצרה יותר או ללא.'**
  String get parkingReminderPassed;

  /// The pencil on FMC-SCR-01: opens the note, end time and reminder (FMC-FR-05 to FR-07).
  ///
  /// In he, this message translates to:
  /// **'עריכת פרטי החניה'**
  String get parkingEditDetails;

  /// Label of the time the parking reminder is shown, on FMC-SCR-01.
  ///
  /// In he, this message translates to:
  /// **'תזכורת'**
  String get parkingReminderTime;

  /// Saves the note, end time and reminder.
  ///
  /// In he, this message translates to:
  /// **'שמירת השינויים'**
  String get parkingSaveChanges;

  /// The server confirmed the changes.
  ///
  /// In he, this message translates to:
  /// **'השינויים נשמרו'**
  String get parkingChangesSaved;

  /// Nothing was changed (FMC-FR-11). reason: the data error message.
  ///
  /// In he, this message translates to:
  /// **'השינויים לא נשמרו. {reason}'**
  String parkingChangesFailed(String reason);

  /// Notification permission denied (FMC-FR-07, FMC-AC-12).
  ///
  /// In he, this message translates to:
  /// **'ההתראות כבויות, ולכן לא תתקבל תזכורת. שעת הסיום נשמרה.'**
  String get parkingReminderNotAllowed;

  /// No notifications in this build.
  ///
  /// In he, this message translates to:
  /// **'אין תזכורות במכשיר הזה. שעת הסיום נשמרה.'**
  String get parkingReminderUnavailable;

  /// Opens a walking route in Google Maps (FMC-FR-10).
  ///
  /// In he, this message translates to:
  /// **'ניווט ברגל'**
  String get parkingNavigate;

  /// No internet (FMC-FR-10, FR-11).
  ///
  /// In he, this message translates to:
  /// **'נדרש חיבור לאינטרנט כדי לפתוח ניווט.'**
  String get parkingNavigateOffline;

  /// No app or browser opened the route (FMC-FR-10).
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לפתוח את Google Maps.'**
  String get parkingNavigateFailed;

  /// Removes the parking and its reminder (FMC-FR-12).
  ///
  /// In he, this message translates to:
  /// **'מצאתי'**
  String get parkingFound;

  /// Confirmation before Found removes the parking (FMC-FR-12).
  ///
  /// In he, this message translates to:
  /// **'מצאת את הרכב?'**
  String get parkingFoundTitle;

  /// Confirmation text before Found.
  ///
  /// In he, this message translates to:
  /// **'החניה השמורה והתזכורת שלה יימחקו.'**
  String get parkingFoundBody;

  /// Found failed (FMC-FR-11). reason: the data error message.
  ///
  /// In he, this message translates to:
  /// **'החניה לא הוסרה. {reason}'**
  String parkingFoundFailed(String reason);

  /// Replaces the parking, after a confirmation (FMC-FR-13).
  ///
  /// In he, this message translates to:
  /// **'חניתי במקום חדש'**
  String get parkingParkedElsewhere;

  /// Confirmation before replacing (FMC-FR-13).
  ///
  /// In he, this message translates to:
  /// **'להחליף את החניה השמורה?'**
  String get parkingReplaceTitle;

  /// Confirmation text before replacing.
  ///
  /// In he, this message translates to:
  /// **'החניה הנוכחית והתזכורת שלה יוחלפו במיקום הנוכחי שלך.'**
  String get parkingReplaceBody;

  /// Confirms the replacement.
  ///
  /// In he, this message translates to:
  /// **'החלפה'**
  String get parkingReplaceConfirm;

  /// The spot was found or removed, e.g. on another device.
  ///
  /// In he, this message translates to:
  /// **'החניה הזו כבר לא שמורה.'**
  String get parkingGone;

  /// Parking reminder notification title (FMC-FR-07). Never contains the location or the note.
  ///
  /// In he, this message translates to:
  /// **'זמן החניה עומד להסתיים'**
  String get parkingNotificationTitle;

  /// Parking reminder notification text. Never contains the location or the note.
  ///
  /// In he, this message translates to:
  /// **'החניה מסתיימת בעוד {minutes} דקות.'**
  String parkingNotificationBody(int minutes);

  /// Map tiles failed to load (offline or the tile server is unavailable).
  ///
  /// In he, this message translates to:
  /// **'לא ניתן לטעון את המפה. מיקום הרכב וניווט ההליכה עדיין זמינים.'**
  String get parkingMapUnavailable;

  /// Fuel Station Finder: tile in Services and page title (FSF-FR-01).
  ///
  /// In he, this message translates to:
  /// **'דלק וטעינה'**
  String get stationTitle;

  /// Screen-reader name of the fuel / charging choice (FSF-FR-03).
  ///
  /// In he, this message translates to:
  /// **'סוג התחנות'**
  String get stationKindsLabel;

  /// Choice: fuel stations.
  ///
  /// In he, this message translates to:
  /// **'דלק'**
  String get stationKindFuel;

  /// Choice: electric charging sites.
  ///
  /// In he, this message translates to:
  /// **'טעינה'**
  String get stationKindCharging;

  /// Type of one station.
  ///
  /// In he, this message translates to:
  /// **'תחנת דלק'**
  String get stationFuel;

  /// Type of one station.
  ///
  /// In he, this message translates to:
  /// **'אתר טעינה'**
  String get stationCharging;

  /// Company filter without a choice (FSF-FR-08).
  ///
  /// In he, this message translates to:
  /// **'חברה: הכול'**
  String get stationCompanyAll;

  /// Company filter with one company.
  ///
  /// In he, this message translates to:
  /// **'חברה: {name}'**
  String stationCompanyOne(String name);

  /// Company filter with several companies; the number chosen.
  ///
  /// In he, this message translates to:
  /// **'חברות: {count}'**
  String stationCompanyCount(int count);

  /// Title of the list of companies.
  ///
  /// In he, this message translates to:
  /// **'סינון לפי חברה'**
  String get stationCompanyTitle;

  /// Closes the list of companies and applies the choice.
  ///
  /// In he, this message translates to:
  /// **'הצגת התחנות'**
  String get stationCompanyApply;

  /// Filter (FSF-FR-09).
  ///
  /// In he, this message translates to:
  /// **'טעינה מהירה בלבד'**
  String get stationFastOnly;

  /// Distance from the user, up to 1,000 metres.
  ///
  /// In he, this message translates to:
  /// **'{distance} מ\' בקו אווירי'**
  String stationMetres(String distance);

  /// Distance from the user, above 1,000 metres.
  ///
  /// In he, this message translates to:
  /// **'{distance} ק\"מ בקו אווירי'**
  String stationKm(String distance);

  /// Distance from the centre of the chosen town (FSF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'{distance} מ\' בקו אווירי ממרכז {town}'**
  String stationMetresFromTown(String distance, String town);

  /// Distance from the centre of the chosen town (FSF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'{distance} ק\"מ בקו אווירי ממרכז {town}'**
  String stationKmFromTown(String distance, String town);

  /// The operator of a charging site (FSF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'מפעיל: {name}'**
  String stationOperator(String name);

  /// Charging points at a site (FSF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'עמדות מהירות: {fast} · עמדות איטיות: {slow}'**
  String stationPoints(int fast, int slow);

  /// Shown with a chosen charging site (FSF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'לא ידוע אם יש כרגע עמדה פנויה.'**
  String get stationAvailability;

  /// Screen-reader name of the map.
  ///
  /// In he, this message translates to:
  /// **'מפת התחנות'**
  String get stationMapLabel;

  /// Screen-reader label of a group of markers (FSF-FR-04).
  ///
  /// In he, this message translates to:
  /// **'{count} תחנות קרובות זו לזו. הגדלת המפה'**
  String stationCluster(int count);

  /// Shown instead of the map (FSF-FR-14).
  ///
  /// In he, this message translates to:
  /// **'המפה דורשת חיבור לאינטרנט. הרשימה זמינה.'**
  String get stationMapOffline;

  /// Sources and dates of the data (FSF-FR-02).
  ///
  /// In he, this message translates to:
  /// **'מקורות: תחנות דלק – משרד האנרגיה, נכון ל-{fuelDate}. אתרי טעינה – משרד התחבורה והבטיחות בדרכים, נכון ל-{chargingDate}. data.gov.il. מרכזי היישובים: © OpenStreetMap contributors.'**
  String stationSource(String fuelDate, String chargingDate);

  /// Screen-reader text while the location is searched.
  ///
  /// In he, this message translates to:
  /// **'טוען תחנות'**
  String get stationLoading;

  /// The bundled file cannot be read.
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לקרוא את רשימת התחנות.'**
  String get stationLoadFailed;

  /// Before the system asks for the location (FSF PRD §9.4).
  ///
  /// In he, this message translates to:
  /// **'כדי להציג את התחנות הקרובות אליך, נדרש מיקום המכשיר. הוא משמש לחישוב המרחק במכשיר בלבד, ולא נשמר ולא נשלח לשרתי CarCare. כדי להציג את המפה, האזור המוצג בה נשלח לספק המפות, OpenStreetMap.'**
  String get stationLocationWhy;

  /// Location permission denied (FSF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'אין הרשאת מיקום. המיקום נדרש רק כדי להציג את התחנות הקרובות אליך. אפשר לבחור יישוב מהרשימה, או לאשר את המיקום בהגדרות.'**
  String get stationLocationDenied;

  /// Location is off for the whole device (FSF-FR-12).
  ///
  /// In he, this message translates to:
  /// **'המיקום כבוי במכשיר. הוא נדרש רק כדי להציג את התחנות הקרובות אליך. אפשר לבחור יישוב מהרשימה, או להפעיל את המיקום בהגדרות.'**
  String get stationLocationOff;

  /// No results (FSF-FR-13).
  ///
  /// In he, this message translates to:
  /// **'אין תחנות שמתאימות לסינון.'**
  String get stationEmpty;

  /// Waze or Google Maps did not open (FSF-FR-10).
  ///
  /// In he, this message translates to:
  /// **'לא הצלחנו לפתוח את האפליקציה. פרטי התחנה מופיעים במסך.'**
  String get stationOpenFailed;

  /// The start of stationMetres and stationMetresFromTown, shown stronger. Must match their first words.
  ///
  /// In he, this message translates to:
  /// **'{distance} מ\''**
  String stationMetresShort(String distance);

  /// The start of stationKm and stationKmFromTown, shown stronger. Must match their first words.
  ///
  /// In he, this message translates to:
  /// **'{distance} ק\"מ'**
  String stationKmShort(String distance);

  /// Label of the number of fast charging points (FSF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'עמדות מהירות'**
  String get stationFastPoints;

  /// Label of the number of slow charging points (FSF-FR-07).
  ///
  /// In he, this message translates to:
  /// **'עמדות איטיות'**
  String get stationSlowPoints;

  /// Title of the list, with fuel only.
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{תחנת דלק אחת} other{{count} תחנות דלק}}'**
  String stationCountFuel(int count);

  /// Title of the list, with charging only.
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{אתר טעינה אחד} other{{count} אתרי טעינה}}'**
  String stationCountCharging(int count);

  /// Title of the list, with fuel and charging.
  ///
  /// In he, this message translates to:
  /// **'{count, plural, =1{תחנה אחת} other{{count} תחנות ואתרי טעינה}}'**
  String stationCountBoth(int count);

  /// Below the title of the list; the distance is a whole text such as stationMetres.
  ///
  /// In he, this message translates to:
  /// **'הקרובה ביותר: {distance}'**
  String stationNearest(String distance);

  /// Button that raises the list over the map.
  ///
  /// In he, this message translates to:
  /// **'הצגת עוד מהרשימה'**
  String get stationListExpand;

  /// Button that lowers the list from the map.
  ///
  /// In he, this message translates to:
  /// **'הצגת המפה'**
  String get stationListCollapse;

  /// Map button; the map shows the user again.
  ///
  /// In he, this message translates to:
  /// **'חזרה למיקום שלי'**
  String get stationRecenter;

  /// Map button; the map shows the chosen town again.
  ///
  /// In he, this message translates to:
  /// **'חזרה למרכז {town}'**
  String stationRecenterTown(String town);

  /// Map button and title of the sheet with stationSource.
  ///
  /// In he, this message translates to:
  /// **'מקורות הנתונים'**
  String get stationSourcesTitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'he'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'he':
      return AppLocalizationsHe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

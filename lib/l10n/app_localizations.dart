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

  /// SCR-02 title.
  ///
  /// In he, this message translates to:
  /// **'לוח מחוונים'**
  String get dashboardTitle;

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

  /// Tooltip / screen-reader label of the account menu in the SCR-02 app bar.
  ///
  /// In he, this message translates to:
  /// **'חשבון'**
  String get accountMenuTooltip;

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

  /// Opens SCR-05 for the selected vehicle.
  ///
  /// In he, this message translates to:
  /// **'לפרטי הרכב'**
  String get dashboardVehicleDetails;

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

  /// Fuel type (optional).
  ///
  /// In he, this message translates to:
  /// **'סוג דלק'**
  String get vehicleFuelTypeLabel;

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

  /// Fuel type.
  ///
  /// In he, this message translates to:
  /// **'בנזין'**
  String get fuelTypePetrol;

  /// Fuel type.
  ///
  /// In he, this message translates to:
  /// **'דיזל'**
  String get fuelTypeDiesel;

  /// Fuel type.
  ///
  /// In he, this message translates to:
  /// **'היברידי'**
  String get fuelTypeHybrid;

  /// Fuel type.
  ///
  /// In he, this message translates to:
  /// **'חשמלי'**
  String get fuelTypeElectric;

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

  /// Validation: year is not a 4-digit number.
  ///
  /// In he, this message translates to:
  /// **'יש להזין שנה בת 4 ספרות'**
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

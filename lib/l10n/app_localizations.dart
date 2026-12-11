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

  /// Subtitle under the product name on SCR-01 (W-01).
  ///
  /// In he, this message translates to:
  /// **'ניהול חכם של הרכב'**
  String get appTagline;

  /// SCR-01 tab: sign in.
  ///
  /// In he, this message translates to:
  /// **'כניסה'**
  String get authTabSignIn;

  /// SCR-01 tab: register.
  ///
  /// In he, this message translates to:
  /// **'הרשמה'**
  String get authTabRegister;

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
  /// **'שליחת קישור'**
  String get resetSendButton;

  /// Closes the password-reset dialog without sending.
  ///
  /// In he, this message translates to:
  /// **'ביטול'**
  String get resetCancelButton;

  /// Neutral confirmation (FR-003, US-01 AC-4). Must not reveal whether the account exists.
  ///
  /// In he, this message translates to:
  /// **'אם קיים חשבון עם כתובת זו, נשלח אליה קישור לאיפוס הסיסמה. אם הקישור פג תוקף, אפשר לבקש קישור חדש כאן.'**
  String get resetConfirmation;

  /// Closes the dialog after the confirmation.
  ///
  /// In he, this message translates to:
  /// **'סגירה'**
  String get resetCloseButton;

  /// SCR-02 title.
  ///
  /// In he, this message translates to:
  /// **'לוח מחוונים'**
  String get dashboardTitle;

  /// SCR-02 empty state heading (US-01 AC-1).
  ///
  /// In he, this message translates to:
  /// **'עדיין אין רכבים'**
  String get dashboardEmptyTitle;

  /// SCR-02 empty state text (US-01 AC-1).
  ///
  /// In he, this message translates to:
  /// **'כדי להתחיל, יש להוסיף רכב.'**
  String get dashboardEmptyBody;

  /// SCR-02 empty-state action (US-01 AC-1). Disabled in Phase 1 (D1).
  ///
  /// In he, this message translates to:
  /// **'הוספת רכב'**
  String get dashboardAddVehicle;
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

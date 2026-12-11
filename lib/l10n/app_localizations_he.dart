// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hebrew (`he`).
class AppLocalizationsHe extends AppLocalizations {
  AppLocalizationsHe([String locale = 'he']) : super(locale);

  @override
  String get appTitle => 'CarCare';

  @override
  String get appTagline => 'ניהול חכם של הרכב';

  @override
  String get authTabSignIn => 'כניסה';

  @override
  String get authTabRegister => 'הרשמה';

  @override
  String get authEmailLabel => 'דוא״ל';

  @override
  String get authPasswordLabel => 'סיסמה';

  @override
  String get authShowPassword => 'הצגת הסיסמה';

  @override
  String get authHidePassword => 'הסתרת הסיסמה';

  @override
  String get authForgotPasswordLink => 'שכחת סיסמה?';

  @override
  String get authSignInButton => 'כניסה';

  @override
  String get authRegisterButton => 'יצירת חשבון';

  @override
  String get authNoAccountPrompt => 'אין לך חשבון?';

  @override
  String get authRegisterLink => 'להרשמה';

  @override
  String get authHaveAccountPrompt => 'כבר יש לך חשבון?';

  @override
  String get authSignInLink => 'לכניסה';

  @override
  String get authInternetNotice =>
      'השימוש באפליקציה דורש חיבור לאינטרנט. הנתונים נשמרים בחשבון שלך וזמינים בכל מכשיר.';

  @override
  String get authSubmitting => 'מתבצעת פעולה, נא להמתין';

  @override
  String get validationEmailRequired => 'יש להזין כתובת דוא״ל';

  @override
  String get validationEmailInvalid => 'כתובת הדוא״ל אינה תקינה';

  @override
  String get validationPasswordRequired => 'יש להזין סיסמה';

  @override
  String validationPasswordTooShort(int minLength) {
    return 'הסיסמה חייבת לכלול לפחות $minLength תווים';
  }

  @override
  String get errorInvalidCredentials =>
      'הדוא״ל או הסיסמה שגויים. נא לנסות שוב.';

  @override
  String get errorEmailAlreadyInUse =>
      'כבר קיים חשבון עם כתובת דוא״ל זו. אפשר להיכנס או לאפס סיסמה.';

  @override
  String get errorWeakPassword =>
      'הסיסמה אינה עומדת בדרישות. נא לבחור סיסמה אחרת.';

  @override
  String get errorNetwork =>
      'אין חיבור לאינטרנט. נא לבדוק את החיבור ולנסות שוב.';

  @override
  String get errorTooManyRequests =>
      'בוצעו יותר מדי ניסיונות. נא לנסות שוב מאוחר יותר.';

  @override
  String get errorUnknown => 'משהו השתבש. נא לנסות שוב.';

  @override
  String get resetTitle => 'איפוס סיסמה';

  @override
  String get resetDescription =>
      'יש להזין את כתובת הדוא״ל של החשבון, ונשלח אליה קישור לאיפוס הסיסמה.';

  @override
  String get resetSendButton => 'שליחת קישור';

  @override
  String get resetCancelButton => 'ביטול';

  @override
  String get resetConfirmation =>
      'אם קיים חשבון עם כתובת זו, נשלח אליה קישור לאיפוס הסיסמה. אם הקישור פג תוקף, אפשר לבקש קישור חדש כאן.';

  @override
  String get resetCloseButton => 'סגירה';

  @override
  String get dashboardTitle => 'לוח מחוונים';

  @override
  String get dashboardEmptyTitle => 'עדיין אין רכבים';

  @override
  String get dashboardEmptyBody => 'כדי להתחיל, יש להוסיף רכב.';

  @override
  String get dashboardAddVehicle => 'הוספת רכב';
}

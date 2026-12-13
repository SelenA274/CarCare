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
  String get resetSendButton => 'שליחת קישור לאיפוס';

  @override
  String get resetConfirmation =>
      'אם קיים חשבון עם כתובת זו, נשלח אליה קישור לאיפוס הסיסמה. אם הקישור פג תוקף, אפשר לבקש קישור חדש דרך ״שכחת סיסמה?״ במסך הכניסה.';

  @override
  String get resetSentTitle => 'כדאי לבדוק את הדוא״ל';

  @override
  String get resetSentDescription =>
      'יש לפתוח את הקישור שבהודעה כדי לבחור סיסמה חדשה. ייתכן שההודעה תגיע תוך כמה דקות, ולכן כדאי לבדוק גם בתיקיית הספאם.';

  @override
  String get dashboardTitle => 'לוח מחוונים';

  @override
  String get dashboardEmptyTitle => 'עדיין אין רכבים';

  @override
  String get dashboardEmptyBody =>
      'כאן יוצגו פרטי הרכב שלך. כדי להתחיל, יש להוסיף רכב.';

  @override
  String get dashboardAddVehicle => 'הוספת רכב';

  @override
  String get authSignInTitle => 'ברוכים השבים';

  @override
  String get authSignInSubtitle => 'כניסה לחשבון CarCare שלך';

  @override
  String get authRegisterTitle => 'יצירת חשבון';

  @override
  String get authRegisterSubtitle => 'כל המידע על הרכב שלך, במקום אחד';

  @override
  String get resetBackToSignIn => 'חזרה לכניסה';

  @override
  String get dashboardAddVehicleComingSoon => 'הוספת רכב תהיה זמינה בקרוב.';

  @override
  String get appearanceSystem => 'לפי המכשיר';

  @override
  String get appearanceLight => 'בהיר';

  @override
  String get appearanceDark => 'כהה';

  @override
  String appearanceTooltip(String mode) {
    return 'מראה: $mode';
  }

  @override
  String get accountMenuTooltip => 'חשבון';

  @override
  String get signOutMenuItem => 'התנתקות';

  @override
  String get signOutDialogTitle => 'להתנתק מהחשבון?';

  @override
  String get signOutDialogBody =>
      'אפשר להיכנס שוב בכל עת עם הדוא״ל והסיסמה. החשבון והנתונים נשמרים.';

  @override
  String get signOutCancel => 'ביטול';

  @override
  String get signOutConfirm => 'התנתקות';
}

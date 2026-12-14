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

  @override
  String get commonRetry => 'ניסיון חוזר';

  @override
  String get commonCancel => 'ביטול';

  @override
  String get commonClose => 'סגירה';

  @override
  String get dashboardMyVehicles => 'הרכבים שלי';

  @override
  String get dashboardSelectedVehicle => 'רכב נבחר';

  @override
  String get dashboardVehicleDetails => 'לפרטי הרכב';

  @override
  String get dashboardNoActiveTitle => 'אין רכבים פעילים';

  @override
  String get garageLoading => 'טוען את הרכבים';

  @override
  String garageLoadFailed(String reason) {
    return 'לא ניתן לטעון את הרכבים. $reason';
  }

  @override
  String get garageTabActive => 'פעילים';

  @override
  String get garageTabArchived => 'ארכיון';

  @override
  String get garageEmptyActiveBody => 'רכבים שיתווספו יופיעו כאן.';

  @override
  String get garageEmptyArchivedTitle => 'אין רכבים בארכיון';

  @override
  String get garageEmptyArchivedBody =>
      'רכבים שיועברו לארכיון יופיעו כאן, יחד עם ההיסטוריה שלהם.';

  @override
  String vehicleMenuTooltip(String name) {
    return 'פעולות עבור $name';
  }

  @override
  String get vehicleActionEdit => 'עריכה';

  @override
  String get vehicleActionArchive => 'העברה לארכיון';

  @override
  String get vehicleActionDelete => 'מחיקה לצמיתות';

  @override
  String get vehicleActionUpdateOdometer => 'עדכון קילומטראז׳';

  @override
  String get vehicleArchivedBadge => 'בארכיון';

  @override
  String get vehicleFormAddTitle => 'הוספת רכב';

  @override
  String get vehicleFormEditTitle => 'עריכת רכב';

  @override
  String get vehicleFormRequiredNote => 'שדות המסומנים ב-* הם שדות חובה.';

  @override
  String get vehicleFormSave => 'שמירה';

  @override
  String get vehicleFormSaving => 'שומר, נא להמתין';

  @override
  String get vehicleMakeLabel => 'יצרן';

  @override
  String get vehicleModelLabel => 'דגם';

  @override
  String get vehicleYearLabel => 'שנת ייצור';

  @override
  String get vehicleLicensePlateLabel => 'מספר רישוי';

  @override
  String get vehicleOdometerLabel => 'קילומטראז׳ (ק״מ)';

  @override
  String get vehicleFuelTypeLabel => 'סוג דלק';

  @override
  String get vehicleInsuranceExpiryLabel => 'תוקף ביטוח';

  @override
  String get vehicleLicenseExpiryLabel => 'תוקף רישיון רכב';

  @override
  String get vehicleNotSpecified => 'לא צוין';

  @override
  String get vehicleDateClear => 'ניקוי התאריך';

  @override
  String vehicleOdometerValue(String value) {
    return '$value ק״מ';
  }

  @override
  String get fuelTypePetrol => 'בנזין';

  @override
  String get fuelTypeDiesel => 'דיזל';

  @override
  String get fuelTypeHybrid => 'היברידי';

  @override
  String get fuelTypeElectric => 'חשמלי';

  @override
  String get vehicleMakeRequired => 'יש להזין יצרן';

  @override
  String get vehicleModelRequired => 'יש להזין דגם';

  @override
  String get vehicleYearRequired => 'יש להזין שנת ייצור';

  @override
  String get vehicleYearInvalid => 'יש להזין שנה בת 4 ספרות';

  @override
  String get vehicleOdometerInvalid => 'יש להזין מספר שלם';

  @override
  String get vehicleOdometerNegative => 'הקילומטראז׳ לא יכול להיות שלילי';

  @override
  String vehicleSaveFailed(String reason) {
    return 'הרכב לא נשמר. $reason הפרטים שהוזנו נשארו בטופס.';
  }

  @override
  String vehicleImageUploadFailed(String reason) {
    return 'התמונה לא הועלתה, ולכן הרכב לא נשמר. $reason אפשר לנסות שוב, או להסיר את התמונה ולשמור בלעדיה.';
  }

  @override
  String get vehicleSaved => 'הרכב נשמר';

  @override
  String get vehicleImageLabel => 'תמונה (לא חובה)';

  @override
  String get vehicleImageHint => 'JPG או PNG, עד 10MB.';

  @override
  String get vehicleImageTakePhoto => 'צילום';

  @override
  String get vehicleImageChooseFromGallery => 'בחירה מהגלריה';

  @override
  String get vehicleImageRemoveSelected => 'הסרת התמונה שנבחרה';

  @override
  String get vehicleImagePending => 'התמונה החדשה תישמר יחד עם הרכב.';

  @override
  String get vehicleImageUnavailable =>
      'תמונות אינן זמינות בגרסה זו של האפליקציה, כי אחסון הקבצים לא הוגדר. אפשר לשמור את הרכב בלי תמונה.';

  @override
  String vehicleImageSemantics(String name) {
    return 'תמונה של $name';
  }

  @override
  String get vehicleImageLoadFailed => 'לא ניתן להציג את התמונה.';

  @override
  String get vehicleArchivedNotice =>
      'הרכב נמצא בארכיון. הפרטים וההיסטוריה שלו נשמרים, ואי אפשר לערוך אותו.';

  @override
  String get vehicleDetailsSection => 'פרטי הרכב';

  @override
  String get vehicleDatesSection => 'תאריכים חשובים';

  @override
  String get vehicleUnavailable => 'הרכב כבר אינו זמין. ייתכן שנמחק.';

  @override
  String archiveDialogTitle(String name) {
    return 'להעביר את $name לארכיון?';
  }

  @override
  String get archiveDialogBody =>
      'הרכב יעבור ללשונית הארכיון, והפרטים וההיסטוריה שלו יישמרו. רכב בארכיון אינו ניתן לעריכה ולא יקבל תזכורות פעילות. בגרסה זו אי אפשר להחזיר רכב מהארכיון.';

  @override
  String get archiveConfirm => 'העברה לארכיון';

  @override
  String get archiveDone => 'הרכב הועבר לארכיון';

  @override
  String archiveFailed(String reason) {
    return 'הרכב לא הועבר לארכיון. $reason';
  }

  @override
  String deleteDialogTitle(String name) {
    return 'למחוק את $name לצמיתות?';
  }

  @override
  String get deleteDialogBody =>
      'הרכב וכל הנתונים המשויכים אליו יימחקו לצמיתות, כולל התמונה וכל רשומה שנשמרה עבורו. אי אפשר לבטל את המחיקה. כדי לשמור את ההיסטוריה, אפשר להעביר את הרכב לארכיון במקום זאת.';

  @override
  String get deleteConfirm => 'מחיקה לצמיתות';

  @override
  String get deleteInProgress => 'מוחק את הרכב ואת הנתונים שלו…';

  @override
  String get deleteDone => 'הרכב נמחק';

  @override
  String get deleteFailedTitle => 'המחיקה לא הושלמה';

  @override
  String deleteFailedBody(String reason) {
    return '$reason אפשר לנסות שוב עכשיו. אם הרכב כבר הוסתר, המחיקה תושלם גם בפעם הבאה שהאפליקציה תיפתח.';
  }

  @override
  String get odometerDialogSave => 'עדכון';

  @override
  String get odometerUpdated => 'הקילומטראז׳ עודכן';

  @override
  String odometerUpdateFailed(String reason) {
    return 'הקילומטראז׳ לא עודכן. $reason';
  }

  @override
  String get dataErrorNetwork =>
      'לא התקבל אישור מהשרת. נא לבדוק את החיבור לאינטרנט ולנסות שוב.';

  @override
  String get dataErrorPermission =>
      'אין הרשאה לפעולה זו. נא להתחבר מחדש ולנסות שוב.';

  @override
  String get dataErrorNotFound => 'הרכב כבר לא קיים. ייתכן שנמחק במכשיר אחר.';

  @override
  String get dataErrorNotAllowed => 'אי אפשר לשנות רכב שנמצא בארכיון.';

  @override
  String get dataErrorFileTooLarge =>
      'הקובץ גדול מ-10MB. נא לבחור קובץ קטן יותר.';

  @override
  String get dataErrorUnsupportedFile =>
      'סוג הקובץ אינו נתמך. אפשר לבחור תמונת JPG או PNG.';

  @override
  String get dataErrorCamera =>
      'אין גישה למצלמה. אפשר לבחור תמונה מהגלריה או להמשיך בלי תמונה.';

  @override
  String get dataErrorGallery =>
      'אין גישה לתמונות במכשיר. אפשר לאשר גישה בהגדרות המכשיר, או להמשיך בלי תמונה.';

  @override
  String get dataErrorFileStorage => 'שמירת קבצים אינה זמינה כרגע.';

  @override
  String get dataErrorStorageQuota =>
      'נפח האחסון שלך מלא (100MB). נא למחוק תמונות או רכבים שכבר אינם נחוצים ולנסות שוב.';

  @override
  String get configurationErrorTitle => 'לא ניתן להפעיל את CarCare';

  @override
  String get configurationErrorMessage =>
      'גרסה זו של האפליקציה אינה מוגדרת כראוי, ולכן היא לא תתחבר לשרת. נא להתקין את הגרסה הרשמית של האפליקציה.';
}

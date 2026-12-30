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
  String languageTooltip(String language) {
    return 'שפה: $language';
  }

  @override
  String get languageHebrew => 'עברית';

  @override
  String get languageEnglish => 'English';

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
  String get vehicleTypeLabel => 'סוג רכב';

  @override
  String get vehicleTypePetrol => 'בנזין';

  @override
  String get vehicleTypeDiesel => 'דיזל';

  @override
  String get vehicleTypeHybrid => 'היברידי';

  @override
  String get vehicleTypePlugInHybrid => 'היברידי נטען';

  @override
  String get vehicleTypeElectric => 'חשמלי';

  @override
  String get vehiclePowertrainLabel => 'שילוב הנעה';

  @override
  String get powertrainElectricPetrol => 'חשמל + בנזין';

  @override
  String get powertrainElectricDiesel => 'חשמל + דיזל';

  @override
  String get vehicleBatteryLabel => 'קיבולת סוללה (קוט״ש)';

  @override
  String vehicleBatteryValue(String value) {
    return '$value קוט״ש';
  }

  @override
  String get vehicleTypeRequired => 'יש לבחור סוג רכב';

  @override
  String get vehiclePowertrainRequired => 'יש לבחור שילוב הנעה';

  @override
  String get vehicleBatteryInvalid => 'יש להזין מספר, למשל 60 או 77.4';

  @override
  String get vehicleBatteryNotPositive =>
      'קיבולת הסוללה חייבת להיות גדולה מאפס';

  @override
  String get vehicleBatteryTooLarge => 'יש להזין עד 1,000 קוט״ש';

  @override
  String get vehicleMakeRequired => 'יש להזין יצרן';

  @override
  String get vehicleModelRequired => 'יש להזין דגם';

  @override
  String get vehicleYearRequired => 'יש להזין שנת ייצור';

  @override
  String get vehicleYearInvalid => 'יש להזין שנה מ-1900 ועד השנה הבאה';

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

  @override
  String get recordsLoading => 'טוען רשומות';

  @override
  String recordsLoadFailed(String reason) {
    return 'לא ניתן לטעון את הרשומות. $reason';
  }

  @override
  String get recordDateNotSet => 'לא נבחר';

  @override
  String get recordDateLabel => 'תאריך';

  @override
  String get recordDateRequired => 'יש לבחור תאריך';

  @override
  String get recordDateInFuture => 'התאריך לא יכול להיות בעתיד';

  @override
  String get recordOdometerLabel => 'קילומטראז׳ (ק״מ)';

  @override
  String get recordOdometerInvalid => 'יש להזין מספר שלם של ק״מ, ספרות בלבד';

  @override
  String get recordOdometerTooLarge =>
      'יש להזין קילומטראז׳ של עד 2,000,000 ק״מ';

  @override
  String get recordCostLabel => 'עלות (₪)';

  @override
  String get recordAmountInvalid => 'יש להזין סכום, למשל 450 או 450.50';

  @override
  String get recordAmountTooManyDecimals =>
      'אפשר לכל היותר 2 ספרות אחרי הנקודה';

  @override
  String get recordAmountTooLarge => 'יש להזין סכום של עד 1,000,000 ₪';

  @override
  String get recordFormRequiredNote => 'שדות המסומנים ב-* הם שדות חובה.';

  @override
  String get recordSave => 'שמירה';

  @override
  String get recordSaving => 'שומר, נא להמתין';

  @override
  String recordSaveFailed(String reason) {
    return 'הרשומה לא נשמרה. $reason הפרטים שהוזנו נשארו בטופס, ואפשר לנסות שוב.';
  }

  @override
  String get recordEdit => 'עריכה';

  @override
  String get recordDelete => 'מחיקה';

  @override
  String get recordDeleting => 'מוחק, נא להמתין';

  @override
  String get recordDeleteConfirm => 'מחיקה';

  @override
  String recordDeleteFailed(String reason) {
    return 'הרשומה לא נמחקה. $reason';
  }

  @override
  String get recordUnavailable =>
      'הרשומה הזו כבר לא קיימת. ייתכן שנמחקה במכשיר אחר.';

  @override
  String get recordsArchivedReadOnly =>
      'הרכב בארכיון. הרשומות שלו נשמרות לצפייה ולא ניתן לשנות אותן.';

  @override
  String litersValue(String value) {
    return '$value ל׳';
  }

  @override
  String kmPerLiterValue(String value) {
    return '$value ק״מ/ל׳';
  }

  @override
  String get dataErrorFiles =>
      'לא ניתן לפתוח את הקבצים במכשיר. אפשר לשמור את הרשומה בלי קובץ מצורף.';

  @override
  String get dataErrorNoAppToOpen =>
      'אין במכשיר אפליקציה שיכולה לפתוח את הקובץ.';

  @override
  String get maintenanceTypePeriodic => 'טיפול תקופתי';

  @override
  String get maintenanceTypeRepair => 'תיקון';

  @override
  String get maintenanceTypeInspection => 'בדיקת רכב';

  @override
  String get maintenanceTypePartReplacement => 'החלפת חלק';

  @override
  String get maintenanceTypeCustom => 'אירוע מותאם';

  @override
  String get maintenanceSourceManual => 'ידני';

  @override
  String get maintenanceSourceInvoice => 'מחשבונית';

  @override
  String get maintenanceTypeFieldLabel => 'סוג אירוע';

  @override
  String get maintenanceTypeRequired => 'יש לבחור סוג אירוע';

  @override
  String get maintenanceCostNegative => 'העלות לא יכולה להיות שלילית';

  @override
  String get maintenanceDescriptionLabel => 'תיאור';

  @override
  String get maintenanceFormAddTitle => 'הוספת רשומת תחזוקה';

  @override
  String get maintenanceFormEditTitle => 'עריכת רשומת תחזוקה';

  @override
  String get maintenanceAttachmentLabel => 'קובץ מצורף';

  @override
  String get maintenanceAttachmentUnavailable =>
      'צירוף קבצים אינו זמין בגרסה זו של האפליקציה כי אחסון הקבצים לא הוגדר. אפשר לשמור את הרשומה בלי קובץ.';

  @override
  String get maintenanceAttachmentPending => 'הקובץ יועלה בעת השמירה.';

  @override
  String get maintenanceAttachmentWillBeRemoved =>
      'הקובץ המצורף יוסר בעת השמירה.';

  @override
  String get maintenanceAttachmentRemove => 'הסרת הקובץ';

  @override
  String get maintenanceAttachmentChooseFile => 'בחירת קובץ (PDF, JPG, PNG)';

  @override
  String get maintenanceAttachmentHint =>
      'קובץ אחד לרשומה: JPG, PNG או PDF, עד 10MB.';

  @override
  String maintenanceAttachmentUploadFailed(String reason) {
    return 'הקובץ לא הועלה, ולכן הרשומה לא נשמרה. $reason אפשר לנסות שוב, או להסיר את הקובץ ולשמור בלעדיו.';
  }

  @override
  String get maintenanceAttachmentPdf => 'מסמך PDF';

  @override
  String get maintenanceAttachmentOpen => 'פתיחה';

  @override
  String maintenanceAttachmentOpenFailed(String reason) {
    return 'לא ניתן לפתוח את הקובץ. $reason';
  }

  @override
  String get maintenanceAttachmentLoadFailed => 'לא ניתן לטעון את התמונה.';

  @override
  String get maintenanceAttachmentImage => 'תמונה מצורפת';

  @override
  String get maintenanceSaved => 'רשומת התחזוקה נשמרה';

  @override
  String get maintenanceDeleted => 'רשומת התחזוקה נמחקה';

  @override
  String get nextServiceTitle => 'ליצור תזכורת לטיפול הבא?';

  @override
  String get nextServiceBody =>
      'טיפול תקופתי נדרש בדרך כלל שוב בעוד כ-6 חודשים. אפשר לשנות את התאריך.';

  @override
  String get nextServiceDateLabel => 'תאריך מוצע';

  @override
  String get nextServiceChangeDate => 'שינוי תאריך';

  @override
  String get nextServiceAccept => 'יצירת תזכורת';

  @override
  String get nextServiceDecline => 'לא עכשיו';

  @override
  String nextServiceSaved(String date) {
    return 'נקבעה תזכורת לטיפול הבא ל-$date';
  }

  @override
  String nextServiceFailed(String reason) {
    return 'התזכורת לא נשמרה. $reason';
  }

  @override
  String get maintenanceHistoryTitle => 'היסטוריית תחזוקה';

  @override
  String get maintenanceAdd => 'הוספת רשומה';

  @override
  String get maintenanceEmptyTitle => 'אין עדיין רשומות תחזוקה';

  @override
  String get maintenanceEmptyBody =>
      'כדאי לתעד טיפולים ותיקונים כדי לשמור את ההיסטוריה המלאה של הרכב.';

  @override
  String get maintenanceEmptyArchivedBody => 'לא תועדו טיפולים לרכב הזה.';

  @override
  String get maintenanceCountLabel => 'רשומות';

  @override
  String get maintenanceTotalLabel => 'עלות כוללת';

  @override
  String get maintenanceHasAttachment => 'קובץ מצורף';

  @override
  String get maintenanceNoCost => 'ללא עלות';

  @override
  String get maintenanceDetailsTitle => 'רשומת תחזוקה';

  @override
  String get maintenanceDetailsSection => 'פרטים';

  @override
  String get maintenanceInvoiceLink => 'חשבונית';

  @override
  String get maintenanceInvoiceLinked => 'מקושרת לחשבונית שאושרה';

  @override
  String get maintenanceDeleteTitle => 'למחוק את רשומת התחזוקה?';

  @override
  String get maintenanceDeleteBody =>
      'הרשומה והקובץ המצורף יימחקו לצמיתות, והעלות שלה תוסר מסיכום ההוצאות.';

  @override
  String get fuelLogTitle => 'יומן תדלוקים';

  @override
  String get fuelAdd => 'הוספת תדלוק';

  @override
  String get fuelFormAddTitle => 'הוספת תדלוק';

  @override
  String get fuelFormEditTitle => 'עריכת תדלוק';

  @override
  String get fuelLitersLabel => 'ליטרים';

  @override
  String get fuelAmountLabel => 'סכום ששולם (₪)';

  @override
  String get fuelOdometerLabel => 'קילומטראז׳ בעת התדלוק (ק״מ)';

  @override
  String get fuelFullTankLabel => 'מיכל מלא';

  @override
  String get fuelFullTankHint =>
      'יש לכבות בתדלוק חלקי. הצריכה מחושבת ממיכל מלא למיכל מלא.';

  @override
  String get fuelLitersRequired => 'יש להזין כמות ליטרים';

  @override
  String get fuelLitersInvalid => 'יש להזין ליטרים, למשל 40 או 40.5';

  @override
  String get fuelLitersNotPositive => 'כמות הליטרים חייבת להיות גדולה מאפס';

  @override
  String get fuelLitersTooLarge => 'יש להזין עד 1,000 ליטרים';

  @override
  String get fuelAmountRequired => 'יש להזין את הסכום ששולם';

  @override
  String get fuelAmountNotPositive => 'הסכום חייב להיות גדול מאפס';

  @override
  String get fuelOdometerRequired => 'יש להזין את הקילומטראז׳';

  @override
  String get fuelDecreaseTitle => 'נמוך מהתדלוק הקודם';

  @override
  String fuelDecreaseBody(String odometer, String previous, String date) {
    return 'הקילומטראז׳ שהוזן ($odometer) נמוך מזה של התדלוק הקודם ($previous ב-$date). אפשר לתקן אותו, או לאשר שהוא נכון. תדלוק שאושר כך לא ישמש לחישוב הצריכה.';
  }

  @override
  String get fuelDecreaseCorrect => 'תיקון';

  @override
  String get fuelDecreaseConfirm => 'אישור ושמירה';

  @override
  String get fuelSaved => 'התדלוק נשמר';

  @override
  String get fuelDeleted => 'התדלוק נמחק';

  @override
  String get fuelDeleteTitle => 'למחוק את התדלוק?';

  @override
  String get fuelConsumptionTitle => 'צריכת דלק';

  @override
  String get fuelLatestConsumption => 'תוצאה אחרונה';

  @override
  String get fuelNotEnoughData => 'אין עדיין מספיק נתונים';

  @override
  String get fuelNotEnoughDataBody =>
      'הצריכה מחושבת בין שני תדלוקים של מיכל מלא. יש להוסיף תדלוקים עם סימון \"מיכל מלא\" כדי לראות אותה.';

  @override
  String get fuelTrendTitle => 'מגמה';

  @override
  String get fuelTrendNotEnough =>
      'אין עדיין מספיק תוצאות למגמה. מגמה מוצגת החל משתי תוצאות צריכה.';

  @override
  String get fuelTrendAverage => 'ממוצע';

  @override
  String get fuelTrendChange => 'שינוי מהתוצאה הקודמת';

  @override
  String get fuelTrendBetter => 'שיפור';

  @override
  String get fuelTrendWorse => 'הרעה';

  @override
  String get fuelTrendSame => 'ללא שינוי';

  @override
  String fuelTrendChartLabel(String count) {
    return 'תרשים צריכה של $count תוצאות';
  }

  @override
  String get fuelHistoryTitle => 'תדלוקים';

  @override
  String get fuelEmptyTitle => 'אין עדיין תדלוקים';

  @override
  String get fuelEmptyBody =>
      'כדאי לרשום כל תדלוק כדי לעקוב אחרי צריכת הדלק והעלויות.';

  @override
  String get fuelEmptyArchivedBody => 'לא נרשמו תדלוקים לרכב הזה.';

  @override
  String get fuelFullTag => 'מיכל מלא';

  @override
  String get fuelPartialTag => 'חלקי';

  @override
  String get fuelExcludedDecrease => 'לא בחישוב: קילומטראז׳ נמוך מהקודם';

  @override
  String get expenseCategoryFuel => 'דלק';

  @override
  String get expenseCategoryMaintenance => 'תחזוקה ותיקונים';

  @override
  String get expenseCategoryInsurance => 'ביטוח';

  @override
  String get expenseCategoryLicensing => 'רישוי ואגרות';

  @override
  String get expenseCategoryTires => 'צמיגים';

  @override
  String get expenseCategoryOther => 'אחר';

  @override
  String get expensesTitle => 'הוצאות';

  @override
  String get expenseAdd => 'הוספת הוצאה';

  @override
  String get expenseFormAddTitle => 'הוספת הוצאה';

  @override
  String get expenseFormEditTitle => 'עריכת הוצאה';

  @override
  String get expenseAmountLabel => 'סכום (₪)';

  @override
  String get expenseCategoryLabel => 'קטגוריה';

  @override
  String get expenseVehicleLabel => 'רכב';

  @override
  String get expenseNoteLabel => 'הערה';

  @override
  String get expenseAmountRequired => 'יש להזין סכום';

  @override
  String get expenseAmountNotPositive => 'הסכום חייב להיות גדול מאפס';

  @override
  String get expenseCategoryRequired => 'יש לבחור קטגוריה';

  @override
  String get expenseVehicleRequired => 'יש לבחור רכב';

  @override
  String get expenseAutoFuelNote =>
      'תדלוקים מיומן התדלוקים נכללים בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות דלק שלא נרשמו שם, כדי שלא ייספרו פעמיים.';

  @override
  String get expenseAutoMaintenanceNote =>
      'עלויות מהיסטוריית התחזוקה נכללות בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות שלא נרשמו שם, כדי שלא ייספרו פעמיים.';

  @override
  String get expenseSaved => 'ההוצאה נשמרה';

  @override
  String get expenseDeleted => 'ההוצאה נמחקה';

  @override
  String get expenseDeleteTitle => 'למחוק את ההוצאה?';

  @override
  String get expenseDeleteBody => 'ההוצאה תימחק לצמיתות ותוסר מהסיכום.';

  @override
  String get expensesMonthlySummary => 'סיכום חודשי';

  @override
  String get expensesMonthTotal => 'סך הכול לחודש';

  @override
  String get expensesPreviousMonth => 'החודש הקודם';

  @override
  String get expensesNextMonth => 'החודש הבא';

  @override
  String get expensesNoData => 'אין נתונים';

  @override
  String get expensesNoDataBody =>
      'לא נרשמו לרכב הזה הוצאות, תדלוקים, טעינות או עלויות תחזוקה בחודש הזה.';

  @override
  String get expensesListTitle => 'רשימת הוצאות';

  @override
  String get expensesFilterRange => 'טווח תאריכים';

  @override
  String expensesRangeValue(String start, String end) {
    return '$start – $end';
  }

  @override
  String get expensesFilterReset => 'הצגת החודש שנבחר';

  @override
  String get expensesRangeTotal => 'סך הכול לטווח';

  @override
  String get expensesRangeEmpty => 'אין הוצאות בטווח התאריכים הזה.';

  @override
  String get expensesSourceManual => 'הוצאה';

  @override
  String get expensesSourceFuel => 'יומן תדלוקים';

  @override
  String get expensesSourceMaintenance => 'יומן טיפולים';

  @override
  String get expensesNoVehicles =>
      'כדי להתחיל לעקוב אחרי הוצאות, יש להוסיף רכב.';

  @override
  String expensesArchivedVehicle(String name) {
    return '$name (בארכיון)';
  }

  @override
  String get expensesIncludesNote =>
      'כולל אוטומטית תדלוקים, טעינות ועלויות תחזוקה.';

  @override
  String dashboardMonthExpenses(String month) {
    return 'הוצאות · $month';
  }

  @override
  String get dashboardAddMaintenance => 'הוספת טיפול';

  @override
  String get vehicleRecordsSection => 'תיעוד ועלויות';

  @override
  String get recordDateInvalid => 'יש לבחור תאריך תקין';

  @override
  String recordTextTooLong(int max) {
    return 'הטקסט ארוך מדי (עד $max). אימוג׳י וחלק מהסמלים נספרים כ-2 או יותר.';
  }

  @override
  String get dashboardScanInvoice => 'סריקת חשבונית';

  @override
  String get invoiceScanTitle => 'סריקת חשבונית';

  @override
  String get invoiceVehicleLabel => 'רכב';

  @override
  String get invoiceChooseIntro =>
      'אפשר לצלם חשבונית טיפול או לבחור קובץ. נקרא ממנה את התאריך, הסוג, התיאור והעלות, והפרטים ייבדקו על ידך לפני שמשהו נשמר.';

  @override
  String get invoiceTakePhoto => 'צילום חשבונית';

  @override
  String get invoiceFileHint => 'JPG, PNG או PDF, עד 10MB.';

  @override
  String get invoiceEnterManually => 'הזנה ידנית';

  @override
  String get invoiceCameraDenied =>
      'המצלמה אינה זמינה או שההרשאה נדחתה. אפשר לבחור קובץ או להזין את הפרטים ידנית.';

  @override
  String get invoiceUnavailable =>
      'סריקת חשבוניות אינה זמינה כרגע, כי אחסון הקבצים המאובטח לא הוגדר. אפשר להזין את הפרטים ידנית.';

  @override
  String get invoicePrivacyTitle => 'לפני הסריקה הראשונה';

  @override
  String get invoicePrivacyBody =>
      'כדי לקרוא את החשבונית, התמונה או הקובץ שלה נשלחים לשירות AI חיצוני (Google Gemini). נשלחת רק החשבונית – לא פרטי החשבון ולא מספר הרישוי. החשבונית נשמרת גם באופן פרטי בחשבון שלך, ורק לך יש גישה אליה. שום דבר לא נשמר בהיסטוריית הטיפולים לפני הבדיקה והאישור שלך.';

  @override
  String get invoicePrivacyAgree => 'הסכמה ושליחה';

  @override
  String get invoicePrivacyDecline => 'לא לשלוח';

  @override
  String get invoiceDeclinedTitle => 'החשבונית לא נשלחה';

  @override
  String get invoiceDeclinedBody =>
      'ללא הסכמה החשבונית אינה נשלחת לשירות ה-AI. אפשר להזין את פרטי הטיפול ידנית.';

  @override
  String get invoiceChooseAnother => 'בחירת חשבונית אחרת';

  @override
  String get invoiceUploading => 'שומרים את החשבונית באופן מאובטח…';

  @override
  String get invoiceReading => 'קוראים את החשבונית…';

  @override
  String get invoiceReadingHint => 'זה לוקח בדרך כלל כמה שניות.';

  @override
  String invoiceUploadFailed(String reason) {
    return 'לא ניתן היה לשמור את החשבונית. $reason';
  }

  @override
  String invoiceReadFailed(String reason) {
    return 'לא ניתן היה לקרוא את החשבונית. $reason';
  }

  @override
  String get invoiceReviewIntro =>
      'כדאי לבדוק את הפרטים שנקראו מהחשבונית ולתקן לפי הצורך. שום דבר לא נשמר לפני לחיצה על ״אישור ושמירה״.';

  @override
  String get invoiceAiNotice =>
      'הפרטים נקראו אוטומטית בעזרת AI ועשויים להכיל טעויות.';

  @override
  String invoiceMissingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count שדות לא נקראו מהחשבונית ומסומנים להזנה ידנית.',
      one: 'שדה אחד לא נקרא מהחשבונית ומסומן להזנה ידנית.',
    );
    return '$_temp0';
  }

  @override
  String get invoiceFieldNotRead => 'לא נקרא מהחשבונית – יש להזין ידנית';

  @override
  String get invoiceConfirmSave => 'אישור ושמירה';

  @override
  String get invoiceCancelReview => 'ביטול ללא שמירה';

  @override
  String get invoiceSaved => 'הטיפול נשמר בהיסטוריה עם התווית ״מחשבונית״';

  @override
  String get invoiceDiscardTitle => 'לצאת בלי לשמור?';

  @override
  String get invoiceDiscardBody => 'לא תיווצר רשומת טיפול מהחשבונית הזו.';

  @override
  String get invoiceDiscardConfirm => 'יציאה בלי שמירה';

  @override
  String get invoiceKeepReviewing => 'המשך בדיקה';

  @override
  String get invoicePreviewLabel => 'החשבונית';

  @override
  String get aiErrorNetwork =>
      'אין חיבור לשירות ה-AI. כדאי לבדוק את החיבור לאינטרנט ולנסות שוב.';

  @override
  String get aiErrorTimeout => 'שירות ה-AI לא ענה בזמן. אפשר לנסות שוב.';

  @override
  String get aiErrorUnavailable =>
      'שירות ה-AI אינו זמין כרגע. אפשר לנסות שוב מאוחר יותר.';

  @override
  String get aiErrorQuota =>
      'שירות ה-AI הגיע למגבלת השימוש שלו כרגע. אפשר לנסות שוב מאוחר יותר.';

  @override
  String get aiErrorRateLimited =>
      'נשלחו יותר מדי בקשות בזמן קצר. כדאי להמתין דקה ולנסות שוב.';

  @override
  String get aiErrorBlocked => 'שירות ה-AI לא יכול היה לעבד את הבקשה הזו.';

  @override
  String get aiErrorInvalidResponse =>
      'לא ניתן היה להשתמש בתשובה של שירות ה-AI. אפשר לנסות שוב.';

  @override
  String get aiErrorNotConfigured =>
      'שירות ה-AI אינו מוגדר בגרסה הזו של האפליקציה.';

  @override
  String get maintenanceInvoiceOriginal => 'החשבונית המקורית';

  @override
  String get invoiceViewOriginal => 'צפייה בחשבונית';

  @override
  String get invoiceOriginalImage => 'תמונת החשבונית המקורית';

  @override
  String get invoiceOriginalLoading => 'טוענים את החשבונית…';

  @override
  String invoiceOriginalLoadFailed(String reason) {
    return 'לא ניתן היה לטעון את החשבונית המקורית. $reason';
  }

  @override
  String get invoiceOriginalMissing => 'החשבונית המקורית אינה זמינה עוד.';

  @override
  String get invoiceOriginalStorageUnavailable =>
      'לא ניתן להציג את החשבונית המקורית בגרסה הזו של האפליקציה, כי אחסון הקבצים המאובטח לא הוגדר.';

  @override
  String get invoiceViewerZoomHint => 'אפשר להגדיל ולהזיז בעזרת שתי אצבעות.';

  @override
  String get assistantTitle => 'עוזר AI';

  @override
  String get assistantDisclaimer =>
      'התשובות נוצרות על ידי AI ‏(Google Gemini) ומהוות הכוונה כללית בלבד, לא אבחון מקצועי. נשלחות רק השאלה שלך, ואם בחרת רכב – פרטיו ורשומותיו, ללא מספר הרישוי. השיחה לא נשמרת.';

  @override
  String get assistantVehicleLabel => 'רכב להקשר (אופציונלי)';

  @override
  String get assistantNoVehicle => 'ללא רכב – שאלה כללית';

  @override
  String get assistantLoadingRecords => 'טוענים את רשומות הרכב…';

  @override
  String assistantRecordsFailed(String reason) {
    return 'לא ניתן היה לטעון את רשומות הרכב. $reason';
  }

  @override
  String get assistantNoMaintenance =>
      'אין עדיין רשומות טיפול לרכב הזה, ולכן התשובות יהיו כלליות.';

  @override
  String get assistantAnalyze => 'ניתוח היסטוריה';

  @override
  String get assistantAnalyzeHint =>
      'יש לבחור רכב כדי לנתח את היסטוריית הטיפולים וההוצאות שלו.';

  @override
  String get assistantEmpty =>
      'אפשר לשאול כל שאלה על הרכב, למשל: ״כל כמה זמן כדאי להחליף שמן?״';

  @override
  String get assistantQuestionLabel => 'השאלה שלך';

  @override
  String get assistantSend => 'שליחה';

  @override
  String get assistantThinking => 'מכינים תשובה…';

  @override
  String assistantFailed(String reason) {
    return 'לא התקבלה תשובה. $reason';
  }

  @override
  String get assistantGuidanceTag => 'הכוונת AI · לא אבחון מקצועי';

  @override
  String get assistantSafetyNotice =>
      'ייתכן שמדובר בתקלה בטיחותית או מכנית. זו אינה אבחנה מקצועית – כדאי לבדוק את הרכב אצל מכונאי מוסמך.';

  @override
  String get assistantGeneralAnswerNote =>
      'אין רשומות טיפול לרכב, ולכן זו תשובה כללית.';

  @override
  String get assistantBasisGeneral => 'מבוסס על: ידע כללי, ללא נתוני רכב';

  @override
  String assistantMaintenanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count רשומות טיפול',
      one: 'רשומת טיפול אחת',
      zero: 'אין רשומות טיפול',
    );
    return '$_temp0';
  }

  @override
  String assistantCostCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count הוצאות נוספות',
      one: 'הוצאה נוספת אחת',
      zero: 'אין הוצאות נוספות',
    );
    return '$_temp0';
  }

  @override
  String assistantBasisVehicle(
    String vehicle,
    String maintenance,
    String costs,
  ) {
    return 'מבוסס על: $vehicle · $maintenance · $costs';
  }

  @override
  String assistantBasisPeriod(String from, String to) {
    return '($from – $to)';
  }

  @override
  String assistantAnalysisRequest(String vehicle) {
    return 'ניתוח היסטוריה: $vehicle';
  }

  @override
  String get assistantAnalysisTitle => 'ניתוח היסטוריה';

  @override
  String get assistantRepeats => 'חזרות';

  @override
  String get assistantUnusualCosts => 'הוצאות חריגות';

  @override
  String get assistantObservations => 'תצפיות';

  @override
  String get assistantSuggestions => 'הצעות (הכוונה בלבד)';

  @override
  String get assistantNothingFound =>
      'לא נמצאו חזרות או הוצאות חריגות בנתונים הקיימים.';

  @override
  String assistantLimited(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'יש רק $count רשומות, ולכן הניתוח מוגבל ואינו מסקנה חד-משמעית.',
      one: 'יש רק רשומה אחת, ולכן הניתוח מוגבל ואינו מסקנה חד-משמעית.',
    );
    return '$_temp0';
  }

  @override
  String get assistantNotEnoughData =>
      'אין מספיק נתונים לניתוח. אפשר להוסיף רשומות טיפול או הוצאות לרכב ולנסות שוב.';

  @override
  String get remindersTitle => 'תזכורות';

  @override
  String get remindersTabUpcoming => 'קרובות';

  @override
  String get remindersTabOverdue => 'באיחור';

  @override
  String get remindersTabCompleted => 'הושלמו';

  @override
  String remindersTabWithCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get remindersEmptyUpcomingTitle => 'אין תזכורות קרובות';

  @override
  String get remindersEmptyUpcomingBody =>
      'תזכורות נוצרות מתאריכי תפוגת הביטוח והרישוי של הרכב, ולאחר רישום טיפול תקופתי.';

  @override
  String get remindersEmptyOverdueTitle => 'אין תזכורות באיחור';

  @override
  String get remindersEmptyOverdueBody =>
      'תזכורות שתאריכן חלף ולא סומנו כהושלמו יופיעו כאן.';

  @override
  String get remindersEmptyCompletedTitle => 'אין תזכורות שהושלמו';

  @override
  String get remindersEmptyCompletedBody =>
      'תזכורות שסימנת כהושלמו יופיעו כאן.';

  @override
  String get remindersNoVehicle =>
      'אין רכב פעיל. תזכורות מוצגות לרכבים פעילים בלבד.';

  @override
  String get reminderTypeInsurance => 'חידוש ביטוח';

  @override
  String get reminderTypeLicense => 'חידוש רישיון רכב';

  @override
  String get reminderTypeNextService => 'טיפול תקופתי הבא';

  @override
  String get reminderStateUpcoming => 'קרובה';

  @override
  String get reminderStateOverdue => 'באיחור';

  @override
  String get reminderStateCompleted => 'הושלמה';

  @override
  String get reminderStateDisabled => 'מושבתת';

  @override
  String reminderDueOn(String date) {
    return 'מועד: $date';
  }

  @override
  String reminderDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'בעוד $count ימים',
      two: 'בעוד יומיים',
      one: 'מחר',
      zero: 'היום',
    );
    return '$_temp0';
  }

  @override
  String reminderDaysOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'באיחור של $count ימים',
      two: 'באיחור של יומיים',
      one: 'באיחור של יום',
    );
    return '$_temp0';
  }

  @override
  String get reminderDetailsTitle => 'פרטי תזכורת';

  @override
  String get reminderVehicleLabel => 'רכב';

  @override
  String get reminderDueLabel => 'תאריך יעד';

  @override
  String get reminderStatusLabel => 'מצב';

  @override
  String get reminderNotificationsLabel => 'התראות';

  @override
  String get reminderNotificationsSchedule => 'יום לפני ובמועד, בשעה 09:00';

  @override
  String get reminderNotificationsNone => 'לא נשלחות התראות';

  @override
  String get reminderOverdueNote =>
      'התאריך חלף והתזכורת לא סומנה כהושלמה. לא יישלחו התראות נוספות.';

  @override
  String get reminderDisabledNote => 'התזכורת מושבתת, ולא יישלחו עבורה התראות.';

  @override
  String get reminderFromVehicleNote =>
      'התאריך נלקח מפרטי הרכב. כדי לשנות אותו, יש לערוך את הרכב.';

  @override
  String get reminderMarkDone => 'סימון כהושלמה';

  @override
  String get reminderMarkDoneTitle => 'לסמן את התזכורת כהושלמה?';

  @override
  String get reminderMarkDoneBody =>
      'ההתראות לתאריך זה ייפסקו. לאחר החידוש, יש לעדכן את תאריך התפוגה החדש בפרטי הרכב, ותיווצר תזכורת חדשה.';

  @override
  String get reminderTurnOff => 'השבתת התזכורת';

  @override
  String get reminderTurnOn => 'הפעלת התזכורת';

  @override
  String get reminderCompleted => 'התזכורת סומנה כהושלמה';

  @override
  String get reminderTurnedOff => 'התזכורת הושבתה. לא יישלחו עבורה התראות.';

  @override
  String get reminderTurnedOn => 'התזכורת הופעלה';

  @override
  String reminderActionFailed(String reason) {
    return 'השינוי לא נשמר. $reason';
  }

  @override
  String get reminderNotFound =>
      'התזכורת אינה קיימת עוד. ייתכן שהתאריך שלה נמחק מפרטי הרכב.';

  @override
  String get reminderUnavailable =>
      'התזכורת אינה זמינה. ייתכן שהרכב הועבר לארכיון או נמחק.';

  @override
  String get reminderLinkedRecordLabel => 'רשומת טיפול';

  @override
  String get reminderOpenRecord => 'הצגת רשומת הטיפול';

  @override
  String get reminderRecordDeleted => 'רשומת הטיפול שנשמרה בהשלמה נמחקה.';

  @override
  String get reminderCompleteServiceTitle => 'השלמת טיפול';

  @override
  String get reminderCompleteServiceNote =>
      'פרטי הטיפול יישמרו ביומן הטיפולים, והתזכורת תסומן כהושלמה.';

  @override
  String get reminderServiceCompleted => 'הטיפול נשמר והתזכורת סומנה כהושלמה';

  @override
  String get notificationsOffBanner =>
      'ההתראות כבויות. התזכורות מוצגות כאן באפליקציה, אך התראות מחוץ לאפליקציה עשויות לא להגיע.';

  @override
  String get notificationsAskBanner =>
      'אפשר לקבל התראה יום לפני ובמועד, בשעה 09:00.';

  @override
  String get notificationsAllow => 'אישור התראות';

  @override
  String get notificationsOpenSettings => 'פתיחת הגדרות ההתראות';

  @override
  String get notificationsPromptTitle => 'לקבל התראות על תזכורות?';

  @override
  String get notificationsPromptBody =>
      'CarCare ישלח התראה יום לפני ובמועד, בשעה 09:00. אפשר לשנות זאת בכל עת בהגדרות המכשיר. גם בלי התראות, התזכורות מוצגות באפליקציה.';

  @override
  String get notificationsPromptAllow => 'המשך';

  @override
  String get notificationsPromptLater => 'לא עכשיו';

  @override
  String get notificationsDeniedSaved =>
      'התזכורת נשמרה. ההתראות כבויות, ולכן ההתראה עשויה לא להגיע; התזכורת מוצגת באפליקציה.';

  @override
  String get dashboardRemindersEmpty => 'אין תזכורות קרובות לרכב זה.';

  @override
  String get notificationChannelName => 'תזכורות';

  @override
  String get notificationChannelDescription => 'תזכורות ביטוח, רישוי וטיפולים';

  @override
  String get notificationInsuranceTomorrow => 'הביטוח מסתיים מחר';

  @override
  String get notificationInsuranceToday => 'הביטוח מסתיים היום';

  @override
  String get notificationLicenseTomorrow => 'רישיון הרכב מסתיים מחר';

  @override
  String get notificationLicenseToday => 'רישיון הרכב מסתיים היום';

  @override
  String get notificationServiceTomorrow => 'טיפול תקופתי מתוכנן למחר';

  @override
  String get notificationServiceToday => 'טיפול תקופתי מתוכנן להיום';

  @override
  String notificationBody(String vehicle) {
    return '$vehicle · הקישו לפתיחת התזכורת';
  }

  @override
  String notificationTestTitle(int number) {
    return 'התראת בדיקה $number';
  }

  @override
  String notificationTestBody(String time) {
    return 'תוזמנה לשעה $time';
  }

  @override
  String get remindersDebugNotifyNow => 'בדיקה: התראה עכשיו';

  @override
  String get remindersDebugSchedule => 'בדיקה: 10 התראות, אחת לדקה';

  @override
  String remindersDebugScheduled(String time) {
    return 'תוזמנו 10 התראות בדיקה, הראשונה בשעה $time';
  }

  @override
  String get remindersMoreActions => 'פעולות נוספות';

  @override
  String get remindersDebugScheduleNineAm =>
      'בדיקה: 10 התראות מחר, 09:00–09:09';

  @override
  String get exactAlarmsPromptTitle => 'לקבל את התזכורות בדיוק בשעה 09:00?';

  @override
  String get exactAlarmsPromptBody =>
      'כדי שהתראות התזכורת יגיעו בזמן, יש לאפשר ל-CarCare להגדיר שעונים מעוררים ותזכורות. במסך הבא יש להפעיל את ההרשאה ולחזור לאפליקציה. בלי ההרשאה, Android עלול להציג תזכורות באיחור של עד שעה.';

  @override
  String get exactAlarmsPromptAllow => 'לפתיחת ההגדרות';

  @override
  String get exactAlarmsBanner =>
      'התזכורות עלולות להגיע באיחור של עד שעה. כדי לקבל אותן בדיוק בשעה 09:00, יש לאפשר שעונים מעוררים ותזכורות.';

  @override
  String get exactAlarmsAllow => 'לאפשר תזמון מדויק';

  @override
  String get remindersDebugTapTest => 'בדיקה: התראה שפותחת תזכורת, בעוד דקה';

  @override
  String get remindersDebugClear => 'בדיקה: הסרת התראות הבדיקה';

  @override
  String get accountSettingsTitle => 'הגדרות חשבון';

  @override
  String get accountProfileSection => 'פרופיל';

  @override
  String get accountEmailLabel => 'דוא״ל';

  @override
  String get accountDisplayNameLabel => 'שם תצוגה';

  @override
  String get accountDisplayNameHint => 'איך האפליקציה תפנה אליך';

  @override
  String get accountDisplayNameTooLong => 'עד 50 תווים';

  @override
  String get accountDisplayNameSave => 'שמירת השם';

  @override
  String get accountDisplayNameSaved => 'השם נשמר';

  @override
  String get accountDisplayNameSaveFailed =>
      'השם לא נשמר. כדאי לבדוק את החיבור ולנסות שוב.';

  @override
  String get accountPreferencesSection => 'העדפות';

  @override
  String get accountLanguageLabel => 'שפה';

  @override
  String get accountNotificationsLabel => 'התראות';

  @override
  String get accountNotificationsGranted => 'מותרות';

  @override
  String get accountNotificationsNotRequested => 'טרם התבקשה הרשאה';

  @override
  String get accountNotificationsDenied =>
      'חסומות: התזכורות יוצגו רק באפליקציה';

  @override
  String get accountNotificationsUnavailable => 'לא זמינות במכשיר זה';

  @override
  String get accountNotificationsOpenSettings => 'פתיחת ההגדרות';

  @override
  String get accountDangerSection => 'מחיקת חשבון';

  @override
  String get accountDeleteButton => 'מחיקת החשבון';

  @override
  String get accountDeleteTitle => 'למחוק את החשבון לצמיתות?';

  @override
  String get accountDeleteBody =>
      'החשבון וכל הנתונים שלו יימחקו מיד ולצמיתות: כל הרכבים (פעילים ובארכיון) עם רשומות הטיפול, התדלוקים, הטעינות, ההוצאות, התזכורות, החשבוניות, התמונות והקבצים, וההגדרות שלך. אי אפשר לבטל את הפעולה. גיבויים נמחקים לפי מדיניות ספק הענן.\n\nיש להזין את הסיסמה לאישור.';

  @override
  String get accountDeletePasswordLabel => 'סיסמה';

  @override
  String get accountDeleteConfirm => 'מחיקה לצמיתות';

  @override
  String get accountDeleteCancel => 'ביטול';

  @override
  String get accountDeleteWrongPassword => 'הסיסמה שגויה. דבר לא נמחק.';

  @override
  String get accountDeleteNetwork =>
      'אין חיבור. החשבון לא נמחק, אך ייתכן שחלק מהנתונים כבר נמחקו. כדאי לבדוק את החיבור ולנסות שוב.';

  @override
  String get accountDeleteFailed =>
      'לא ניתן היה למחוק את החשבון. ייתכן שחלק מהנתונים כבר נמחקו. כדאי לנסות שוב מאוחר יותר.';

  @override
  String get accountDeleted => 'החשבון וכל הנתונים שלו נמחקו.';

  @override
  String kwhPer100KmValue(String value) {
    return '$value קוט״ש/100 ק״מ';
  }

  @override
  String costPer100KmValue(String value) {
    return '$value ל-100 ק״מ';
  }

  @override
  String tariffValue(String value) {
    return '$value לקוט״ש';
  }

  @override
  String get dataErrorVehicleType =>
      'הרשומה לא מתאימה לסוג הרכב. ייתכן שסוג הרכב שונה במכשיר אחר.';

  @override
  String get chargingLogTitle => 'יומן טעינות';

  @override
  String get fuelAndChargingLogTitle => 'יומן תדלוקים וטעינות';

  @override
  String get chargingAdd => 'הוספת טעינה';

  @override
  String get chargingFormEditTitle => 'עריכת טעינה';

  @override
  String get recordTimeLabel => 'שעה';

  @override
  String get chargingEnergyLabel => 'אנרגיה שנטענה (קוט״ש)';

  @override
  String get chargingLocationLabel => 'מקום הטעינה';

  @override
  String get chargingLocationHome => 'בית';

  @override
  String get chargingLocationPublic => 'עמדה ציבורית';

  @override
  String get chargingLocationOther => 'אחר';

  @override
  String get chargingOdometerLabel => 'קילומטראז׳ בעת הטעינה (ק״מ)';

  @override
  String get chargingBatteryBeforeLabel => 'סוללה לפני הטעינה (%)';

  @override
  String get chargingBatteryAfterLabel => 'סוללה אחרי הטעינה (%)';

  @override
  String get chargingAmountHint => 'בטעינה חינם יש להזין 0';

  @override
  String get recordTimeInFuture => 'השעה לא יכולה להיות בעתיד';

  @override
  String get chargingEnergyRequired => 'יש להזין את האנרגיה שנטענה';

  @override
  String get chargingEnergyInvalid => 'יש להזין מספר, למשל 40 או 40.5';

  @override
  String get chargingEnergyNotPositive => 'האנרגיה חייבת להיות גדולה מאפס';

  @override
  String get chargingEnergyTooLarge => 'יש להזין עד 1,000 קוט״ש';

  @override
  String get chargingLocationRequired => 'יש לבחור את מקום הטעינה';

  @override
  String get chargingAmountRequired =>
      'יש להזין את הסכום ששולם, או 0 לטעינה חינם';

  @override
  String get chargingAmountNegative => 'הסכום לא יכול להיות שלילי';

  @override
  String get chargingBatteryRequired => 'יש להזין את אחוז הסוללה';

  @override
  String get chargingBatteryInvalid => 'יש להזין מספר שלם מ-0 עד 100';

  @override
  String get chargingBatteryNotHigher =>
      'האחוז אחרי הטעינה חייב להיות גבוה מהאחוז לפניה';

  @override
  String get chargingCostTitle => 'עלות הטעינה';

  @override
  String get chargingCostPending => 'העלות תחושב אחרי הזנת האנרגיה.';

  @override
  String chargingCostFormula(String energy, String tariff) {
    return '$energy × $tariff';
  }

  @override
  String get chargingRecordTariffNote => 'לפי התעריף שנשמר עם הטעינה הזו.';

  @override
  String get chargingNoTariff =>
      'לא הוגדר תעריף חשמל ביתי. אפשר להגדיר אותו פעם אחת כדי שעלות הטעינות בבית תחושב, או להזין סכום לטעינה הזו.';

  @override
  String get chargingTariffNeeded => 'יש להגדיר תעריף או להזין סכום';

  @override
  String get chargingTariffLoading => 'טוען את תעריף החשמל';

  @override
  String get chargingTariffLoadFailed =>
      'לא ניתן לטעון את תעריף החשמל הביתי. אפשר לנסות שוב או להזין סכום.';

  @override
  String get chargingSetTariff => 'הגדרת תעריף';

  @override
  String get chargingEnterAmount => 'הזנת סכום';

  @override
  String get chargingSaved => 'הטעינה נשמרה';

  @override
  String get chargingDeleted => 'הטעינה נמחקה';

  @override
  String get chargingDeleteTitle => 'למחוק את הטעינה?';

  @override
  String energyDeleteBody(String kind, String effect) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'refuel': 'התדלוק יימחק',
      'other': 'הטעינה תימחק',
    });
    String _temp1 = intl.Intl.selectLogic(effect, {
      'consumption': 'הצריכה וסיכום ההוצאות יחושבו מחדש.',
      'cost': 'העלות ל-100 ק״מ וסיכום ההוצאות יחושבו מחדש.',
      'other': 'סיכום ההוצאות יחושב מחדש.',
    });
    return '$_temp0 לצמיתות. $_temp1';
  }

  @override
  String get energyDecreaseTitle => 'נמוך מהרשומה הקודמת';

  @override
  String energyDecreaseBody(
    String odometer,
    String previousKind,
    String previous,
    String date,
    String effect,
  ) {
    String _temp0 = intl.Intl.selectLogic(previousKind, {
      'refuel': 'התדלוק הקודם',
      'other': 'הטעינה הקודמת',
    });
    String _temp1 = intl.Intl.selectLogic(effect, {
      'consumption': 'רשומה שאושרה כך לא תשמש לחישוב הצריכה.',
      'cost': 'אם הוא יאושר, העלות ל-100 ק״מ תחושב מהרשומה הזו והלאה.',
      'other': '',
    });
    return 'הקילומטראז׳ שהוזן ($odometer) נמוך מזה של $_temp0 ($previous ב-$date). אפשר לתקן אותו, או לאשר שהוא נכון. $_temp1';
  }

  @override
  String get chargingHistoryTitle => 'טעינות';

  @override
  String get chargingEmptyTitle => 'אין עדיין טעינות';

  @override
  String get chargingEmptyBody =>
      'כדאי לרשום כל טעינה כדי לעקוב אחרי צריכת החשמל והעלויות.';

  @override
  String get chargingEmptyArchivedBody => 'לא נרשמו טעינות לרכב הזה.';

  @override
  String get energyEmptyBody =>
      'כדאי לרשום כל תדלוק וכל טעינה כדי לראות את עלות האנרגיה ל-100 ק״מ.';

  @override
  String chargingBatteryRange(String before, String after) {
    return 'סוללה מ-$before% ל-$after%';
  }

  @override
  String get electricConsumptionTitle => 'צריכת חשמל';

  @override
  String get electricNotEnoughDataBody =>
      'הצריכה מחושבת בין שתי טעינות עוקבות, לפי אחוזי הסוללה והקילומטראז׳.';

  @override
  String get electricNoCapacityTitle => 'חסרה קיבולת הסוללה';

  @override
  String get electricNoCapacityBody =>
      'כדי לחשב את צריכת החשמל, יש להוסיף את קיבולת הסוללה לפרטי הרכב.';

  @override
  String get electricAddCapacity => 'הוספת קיבולת סוללה';

  @override
  String get energyCostTitle => 'עלות אנרגיה';

  @override
  String get energyCostEstimate => 'הערכה';

  @override
  String get energyCostNote =>
      'מחושב מהתדלוקים והטעינות יחד. ברכב פלאג-אין אי אפשר לחשב צריכת דלק וצריכת חשמל בנפרד.';

  @override
  String get energyCostNotEnoughBody =>
      'העלות ל-100 ק״מ מחושבת משני תדלוקים או טעינות לפחות, בקילומטראז׳ שונה.';

  @override
  String get energyRangeStart =>
      'חישוב העלות מתחיל כאן: קילומטראז׳ נמוך מהקודם';

  @override
  String get expenseCategoryCharging => 'טעינה';

  @override
  String get expensesSourceCharging => 'יומן טעינות';

  @override
  String get expenseAutoChargingNote =>
      'טעינות מיומן הטעינות נכללות בסיכום אוטומטית. כדאי להשתמש בטופס הזה רק לעלויות טעינה שלא נרשמו שם, כדי שלא ייספרו פעמיים.';

  @override
  String get fuelFullTankHintPlugIn => 'יש לכבות בתדלוק חלקי.';

  @override
  String get homeTariffLabel => 'תעריף חשמל ביתי';

  @override
  String get homeTariffNotSet => 'לא הוגדר. משמש לחישוב עלות הטעינה בבית.';

  @override
  String get homeTariffLoadFailed =>
      'לא ניתן לטעון את התעריף. אפשר ללחוץ כדי לנסות שוב.';

  @override
  String get homeTariffFieldLabel => 'מחיר לקוט״ש (₪)';

  @override
  String get homeTariffHint =>
      'כפי שמופיע בחשבון החשמל. טעינות שכבר נרשמו שומרות על העלות שלהן.';

  @override
  String get homeTariffRequired => 'יש להזין את המחיר לקוט״ש';

  @override
  String get homeTariffInvalid => 'יש להזין מחיר, למשל 0.64';

  @override
  String get homeTariffTooManyDecimals => 'אפשר לכל היותר 4 ספרות אחרי הנקודה';

  @override
  String get homeTariffNotPositive => 'המחיר חייב להיות גדול מאפס';

  @override
  String get homeTariffTooLarge => 'יש להזין מחיר של עד 10 ₪';

  @override
  String get homeTariffRemove => 'הסרת התעריף';

  @override
  String get homeTariffSaved => 'התעריף נשמר';

  @override
  String get homeTariffRemoved => 'התעריף הוסר';

  @override
  String homeTariffSaveFailed(String reason) {
    return 'התעריף לא נשמר. $reason';
  }

  @override
  String get assistantBasisCharging => 'סיכום טעינות';

  @override
  String get navHome => 'בית';

  @override
  String get navMyCar => 'הרכב שלי';

  @override
  String get navAdd => 'הוספת רשומה';

  @override
  String get navServices => 'שירותים';

  @override
  String get navAccount => 'החשבון שלי';

  @override
  String get vehicleSwitcherTitle => 'בחירת רכב';

  @override
  String vehicleSwitcherLabel(String name) {
    return 'הרכב הנבחר: $name. החלפת רכב';
  }

  @override
  String addRecordFor(String name) {
    return 'רישום עבור $name';
  }

  @override
  String get addRecordNoVehicle => 'כדי להוסיף רשומה, צריך קודם להוסיף רכב.';

  @override
  String get dashboardRefuelled => 'תדלקתי';

  @override
  String get dashboardCharged => 'טענתי';

  @override
  String get serviceUnavailable =>
      'השירות אינו זמין בגרסה זו. שאר האפליקציה פועלת כרגיל.';

  @override
  String get accountAppearanceLabel => 'מראה';

  @override
  String get finderTitle => 'מוסכים ומכוני רישוי';

  @override
  String get finderKindGarages => 'מוסכים';

  @override
  String get finderKindTestCentres => 'מכוני רישוי';

  @override
  String get finderKindGarage => 'מוסך מורשה';

  @override
  String get finderKindTestCentre => 'מכון רישוי';

  @override
  String get finderNearMe => 'קרוב אליי';

  @override
  String finderPlaceLabel(String place) {
    return 'אזור החיפוש: $place. שינוי';
  }

  @override
  String get finderChooseTown => 'בחירת יישוב';

  @override
  String get finderOtherTown => 'בחירת יישוב אחר';

  @override
  String get finderTownSearch => 'חיפוש יישוב';

  @override
  String get finderTownNone => 'לא נמצא יישוב בשם הזה.';

  @override
  String get finderFilterLabel => 'סינון לפי סוג תיקון';

  @override
  String get finderGroupMechanics => 'מכונאות';

  @override
  String get finderGroupElectrics => 'חשמל רכב';

  @override
  String get finderGroupBody => 'פחחות וצבע';

  @override
  String get finderGroupTyres => 'צמיגים';

  @override
  String get finderGroupSuspension => 'מתלים ובלמים';

  @override
  String get finderGroupAirConditioning => 'מיזוג אוויר';

  @override
  String get finderGroupHybrid => 'היברידי וחשמלי';

  @override
  String get finderGroupChecks => 'בדיקות רכב';

  @override
  String finderDistance(String km) {
    return 'כ-$km ק\"מ, לפי מרכז היישוב';
  }

  @override
  String get finderDistanceUnderOne => 'פחות מ-1 ק\"מ, לפי מרכז היישוב';

  @override
  String finderSource(String date) {
    return 'מקור: משרד התחבורה והבטיחות בדרכים, data.gov.il. הנתונים נכונים ל-$date. מרכזי היישובים: © OpenStreetMap contributors.';
  }

  @override
  String get finderLoading => 'טוען מוסכים';

  @override
  String get finderLoadFailed => 'לא הצלחנו לקרוא את רשימת המוסכים.';

  @override
  String get finderLocationWhy =>
      'כדי להציג את המוסכים הקרובים אליך, נדרש המיקום המשוער של המכשיר. הוא משמש לחישוב המרחק במכשיר בלבד, ולא נשמר ולא נשלח.';

  @override
  String get finderLocationAllow => 'שיתוף מיקום';

  @override
  String get finderLocationDenied =>
      'אין הרשאת מיקום. המיקום נדרש רק כדי להציג את המוסכים הקרובים אליך. אפשר לבחור יישוב מהרשימה, או לאשר את המיקום בהגדרות.';

  @override
  String get finderLocationOff =>
      'המיקום כבוי במכשיר. הוא נדרש רק כדי להציג את המוסכים הקרובים אליך. אפשר לבחור יישוב מהרשימה, או להפעיל את המיקום בהגדרות.';

  @override
  String get finderOpenSettings => 'פתיחת ההגדרות';

  @override
  String get finderLocationTimeout =>
      'לא הצלחנו לאתר את המיקום. אפשר לנסות שוב או לבחור יישוב.';

  @override
  String get finderEmptyTitle => 'לא נמצאו תוצאות';

  @override
  String finderEmptyFiltered(String town) {
    return 'אין ביישוב $town מוסך שמורשה לסוגי התיקון שנבחרו.';
  }

  @override
  String finderEmptyGarages(String town) {
    return 'אין ברשימה מוסך ביישוב $town.';
  }

  @override
  String finderEmptyTestCentres(String town) {
    return 'אין ברשימה מכון רישוי ביישוב $town.';
  }

  @override
  String get finderClearFilter => 'ניקוי הסינון';

  @override
  String get finderAddress => 'כתובת';

  @override
  String get finderPhone => 'טלפון';

  @override
  String get finderNoPhone => 'אין מספר טלפון';

  @override
  String get finderServices => 'סוגי תיקון מורשים';

  @override
  String get finderCallFirst =>
      'שעות הפתיחה והדירוגים אינם במאגר. מומלץ להתקשר לפני הנסיעה.';

  @override
  String get finderDial => 'חיוג';

  @override
  String get finderNavigate => 'ניווט';

  @override
  String get finderNavigateWith => 'ניווט באמצעות';

  @override
  String get finderOpenMaps => 'הצגה ב-Google Maps';

  @override
  String get finderOffline => 'נדרש חיבור לאינטרנט כדי לפתוח ניווט או מפות.';

  @override
  String get finderOpenFailed =>
      'לא הצלחנו לפתוח את האפליקציה. הכתובת והטלפון מופיעים במסך.';

  @override
  String get parkingParkedHere => 'חניתי כאן';

  @override
  String get parkingLocating => 'מאתרים את המיקום…';

  @override
  String get parkingSaving => 'שומרים את החניה…';

  @override
  String get parkingLoading => 'טוענים את החניה…';

  @override
  String get parkingSaved => 'החניה נשמרה';

  @override
  String get parkingSavedLate => 'השינוי האחרון בחניה נשמר בכל זאת.';

  @override
  String parkingSaveFailed(String reason) {
    return 'החניה לא נשמרה. $reason';
  }

  @override
  String parkingLoadFailed(String reason) {
    return 'לא הצלחנו להציג את החניה. $reason';
  }

  @override
  String get parkingCardTitle => 'הרכב חונה';

  @override
  String get parkingCardOpen => 'פתיחת פרטי החניה';

  @override
  String parkingTimeLeft(String time) {
    return 'נותרו $time';
  }

  @override
  String parkingEndsAt(String time) {
    return 'עד $time';
  }

  @override
  String parkingDurationHoursMinutes(int hours, int minutes) {
    return '$hours שע׳ $minutes דק׳';
  }

  @override
  String parkingDurationMinutes(int minutes) {
    return '$minutes דק׳';
  }

  @override
  String get parkingTimeEnded => 'זמן החניה הסתיים';

  @override
  String get parkingSheetTitle => 'שמירת מקום החניה';

  @override
  String get parkingLocationWhy =>
      'כדי לשמור איפה החנית, נדרש מיקום המכשיר בזמן השימוש באפליקציה. המקום נשמר בחשבון שלך. הצגת המפה שולחת לספק המפות את האזור המוצג, וניווט ברגל מעביר ל-Google Maps את מיקום הרכב.';

  @override
  String get parkingLocationAllow => 'שיתוף מיקום';

  @override
  String get parkingLocationDenied =>
      'אין הרשאת מיקום. אפשר לאשר אותה בהגדרות, או לשמור הערה בלבד.';

  @override
  String get parkingLocationOff =>
      'המיקום כבוי במכשיר. אפשר להפעיל אותו בהגדרות, או לשמור הערה בלבד.';

  @override
  String get parkingLocationTimeout =>
      'לא הצלחנו לאתר את המיקום תוך 15 שניות. אפשר לנסות שוב, או לשמור הערה בלבד.';

  @override
  String get parkingLocationFound => 'המיקום אותר.';

  @override
  String get parkingSaveLocation => 'שמירת המיקום';

  @override
  String get parkingOpenSettings => 'פתיחת ההגדרות';

  @override
  String get parkingNoteOnlyTitle => 'או לשמור הערה בלבד';

  @override
  String get parkingNoteLabel => 'הערה';

  @override
  String get parkingNoteHint => 'למשל: קומה מינוס 2, עמוד B14';

  @override
  String get parkingNoteRequired => 'כדי לשמור חניה בלי מיקום, יש לכתוב הערה.';

  @override
  String get parkingNoteTooLong => 'ההערה יכולה להכיל עד 100 תווים.';

  @override
  String get parkingSaveNoteOnly => 'שמירת הערה בלבד';

  @override
  String get parkingDetailsTitle => 'איפה החניתי';

  @override
  String get parkingMapLabel => 'מפת האזור של הרכב';

  @override
  String get parkingMapCredit => '© OpenStreetMap contributors';

  @override
  String get parkingMarkerCar => 'הרכב שלך';

  @override
  String get parkingMarkerYou => 'המיקום שלך';

  @override
  String get parkingLegendCar => 'הרכב החונה';

  @override
  String get parkingApproximate => 'המיקום משוער, כדאי להוסיף הערה';

  @override
  String parkingDistance(String distance) {
    return '$distance ממך בקו אווירי';
  }

  @override
  String parkingMeters(String meters) {
    return '$meters מ׳';
  }

  @override
  String parkingKilometers(String km) {
    return '$km ק״מ';
  }

  @override
  String get parkingYouExplain =>
      'כדי להציג את המיקום שלך ואת המרחק לרכב, יש לשתף את המיקום.';

  @override
  String get parkingYouDenied =>
      'אין הרשאת מיקום, ולכן המיקום שלך והמרחק לא מוצגים. אפשר לאשר אותה בהגדרות.';

  @override
  String get parkingYouOff =>
      'המיקום כבוי במכשיר, ולכן המיקום שלך והמרחק לא מוצגים.';

  @override
  String get parkingYouTimeout =>
      'לא הצלחנו לאתר את המיקום שלך, ולכן המרחק לא מוצג.';

  @override
  String parkingSavedAt(String time) {
    return 'נשמרה $time';
  }

  @override
  String get parkingDetailsSection => 'פרטי החניה';

  @override
  String get parkingEndTimeLabel => 'שעת סיום';

  @override
  String get parkingEndTimeNone => 'לא נקבעה';

  @override
  String get parkingSetEndTime => 'קביעת שעת סיום';

  @override
  String get parkingEndDate => 'תאריך';

  @override
  String get parkingEndHour => 'שעה';

  @override
  String get parkingRemoveEndTime => 'הסרת שעת הסיום';

  @override
  String get parkingEndTimeInPast =>
      'שעת הסיום עברה. יש לבחור שעה מאוחרת יותר.';

  @override
  String get parkingReminderLabel => 'תזכורת לפני הסיום';

  @override
  String get parkingReminderNone => 'ללא';

  @override
  String parkingReminderOption(int minutes) {
    return '$minutes דק׳ לפני';
  }

  @override
  String get parkingReminderPassedHint => 'תזכורת שמועדה כבר עבר אינה זמינה.';

  @override
  String get parkingReminderPassed =>
      'מועד התזכורת כבר עבר. אפשר לבחור תזכורת קצרה יותר או ללא.';

  @override
  String get parkingEditDetails => 'עריכת פרטי החניה';

  @override
  String get parkingReminderTime => 'תזכורת';

  @override
  String get parkingSaveChanges => 'שמירת השינויים';

  @override
  String get parkingChangesSaved => 'השינויים נשמרו';

  @override
  String parkingChangesFailed(String reason) {
    return 'השינויים לא נשמרו. $reason';
  }

  @override
  String get parkingReminderNotAllowed =>
      'ההתראות כבויות, ולכן לא תתקבל תזכורת. שעת הסיום נשמרה.';

  @override
  String get parkingReminderUnavailable =>
      'אין תזכורות במכשיר הזה. שעת הסיום נשמרה.';

  @override
  String get parkingNavigate => 'ניווט ברגל';

  @override
  String get parkingNavigateOffline => 'נדרש חיבור לאינטרנט כדי לפתוח ניווט.';

  @override
  String get parkingNavigateFailed => 'לא הצלחנו לפתוח את Google Maps.';

  @override
  String get parkingFound => 'מצאתי';

  @override
  String get parkingFoundTitle => 'מצאת את הרכב?';

  @override
  String get parkingFoundBody => 'החניה השמורה והתזכורת שלה יימחקו.';

  @override
  String parkingFoundFailed(String reason) {
    return 'החניה לא הוסרה. $reason';
  }

  @override
  String get parkingParkedElsewhere => 'חניתי במקום חדש';

  @override
  String get parkingReplaceTitle => 'להחליף את החניה השמורה?';

  @override
  String get parkingReplaceBody =>
      'החניה הנוכחית והתזכורת שלה יוחלפו במיקום הנוכחי שלך.';

  @override
  String get parkingReplaceConfirm => 'החלפה';

  @override
  String get parkingGone => 'החניה הזו כבר לא שמורה.';

  @override
  String get parkingNotificationTitle => 'זמן החניה עומד להסתיים';

  @override
  String parkingNotificationBody(int minutes) {
    return 'החניה מסתיימת בעוד $minutes דקות.';
  }

  @override
  String get parkingMapUnavailable =>
      'לא ניתן לטעון את המפה. מיקום הרכב וניווט ההליכה עדיין זמינים.';

  @override
  String get stationTitle => 'דלק וטעינה';

  @override
  String get stationKindsLabel => 'סוג התחנות';

  @override
  String get stationKindFuel => 'דלק';

  @override
  String get stationKindCharging => 'טעינה';

  @override
  String get stationFuel => 'תחנת דלק';

  @override
  String get stationCharging => 'אתר טעינה';

  @override
  String get stationCompanyAll => 'חברה: הכול';

  @override
  String stationCompanyOne(String name) {
    return 'חברה: $name';
  }

  @override
  String stationCompanyCount(int count) {
    return 'חברות: $count';
  }

  @override
  String get stationCompanyTitle => 'סינון לפי חברה';

  @override
  String get stationCompanyApply => 'הצגת התחנות';

  @override
  String get stationFastOnly => 'טעינה מהירה בלבד';

  @override
  String stationMetres(String distance) {
    return '$distance מ\' בקו אווירי';
  }

  @override
  String stationKm(String distance) {
    return '$distance ק\"מ בקו אווירי';
  }

  @override
  String stationMetresFromTown(String distance, String town) {
    return '$distance מ\' בקו אווירי ממרכז $town';
  }

  @override
  String stationKmFromTown(String distance, String town) {
    return '$distance ק\"מ בקו אווירי ממרכז $town';
  }

  @override
  String stationOperator(String name) {
    return 'מפעיל: $name';
  }

  @override
  String stationPoints(int fast, int slow) {
    return 'עמדות מהירות: $fast · עמדות איטיות: $slow';
  }

  @override
  String get stationAvailability => 'לא ידוע אם יש כרגע עמדה פנויה.';

  @override
  String get stationMapLabel => 'מפת התחנות';

  @override
  String stationCluster(int count) {
    return '$count תחנות קרובות זו לזו. הגדלת המפה';
  }

  @override
  String get stationMapOffline => 'המפה דורשת חיבור לאינטרנט. הרשימה זמינה.';

  @override
  String stationSource(String fuelDate, String chargingDate) {
    return 'מקורות: תחנות דלק – משרד האנרגיה, נכון ל-$fuelDate. אתרי טעינה – משרד התחבורה והבטיחות בדרכים, נכון ל-$chargingDate. data.gov.il. מרכזי היישובים: © OpenStreetMap contributors.';
  }

  @override
  String get stationLoading => 'טוען תחנות';

  @override
  String get stationLoadFailed => 'לא הצלחנו לקרוא את רשימת התחנות.';

  @override
  String get stationLocationWhy =>
      'כדי להציג את התחנות הקרובות אליך, נדרש מיקום המכשיר. הוא משמש לחישוב המרחק במכשיר בלבד, ולא נשמר ולא נשלח לשרתי CarCare. כדי להציג את המפה, האזור המוצג בה נשלח לספק המפות, OpenStreetMap.';

  @override
  String get stationLocationDenied =>
      'אין הרשאת מיקום. המיקום נדרש רק כדי להציג את התחנות הקרובות אליך. אפשר לבחור יישוב מהרשימה, או לאשר את המיקום בהגדרות.';

  @override
  String get stationLocationOff =>
      'המיקום כבוי במכשיר. הוא נדרש רק כדי להציג את התחנות הקרובות אליך. אפשר לבחור יישוב מהרשימה, או להפעיל את המיקום בהגדרות.';

  @override
  String get stationEmpty => 'אין תחנות שמתאימות לסינון.';

  @override
  String get stationOpenFailed =>
      'לא הצלחנו לפתוח את האפליקציה. פרטי התחנה מופיעים במסך.';

  @override
  String stationMetresShort(String distance) {
    return '$distance מ\'';
  }

  @override
  String stationKmShort(String distance) {
    return '$distance ק\"מ';
  }

  @override
  String get stationFastPoints => 'עמדות מהירות';

  @override
  String get stationSlowPoints => 'עמדות איטיות';

  @override
  String stationCountFuel(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString תחנות דלק',
      one: 'תחנת דלק אחת',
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
      other: '$countString אתרי טעינה',
      one: 'אתר טעינה אחד',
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
      other: '$countString תחנות ואתרי טעינה',
      one: 'תחנה אחת',
    );
    return '$_temp0';
  }

  @override
  String stationNearest(String distance) {
    return 'הקרובה ביותר: $distance';
  }

  @override
  String get stationListExpand => 'הצגת עוד מהרשימה';

  @override
  String get stationListCollapse => 'הצגת המפה';

  @override
  String get stationRecenter => 'חזרה למיקום שלי';

  @override
  String stationRecenterTown(String town) {
    return 'חזרה למרכז $town';
  }

  @override
  String get stationSourcesTitle => 'מקורות הנתונים';
}

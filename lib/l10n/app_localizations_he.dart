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
  String get fuelDeleteBody =>
      'התדלוק יימחק לצמיתות. הצריכה וסיכום ההוצאות יחושבו מחדש.';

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
  String get fuelTrendWorse => 'ירידה';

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
      'לא נרשמו לרכב הזה הוצאות, תדלוקים או עלויות תחזוקה בחודש הזה.';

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
  String get expensesIncludesNote => 'כולל אוטומטית תדלוקים ועלויות תחזוקה.';

  @override
  String get dashboardQuickActions => 'פעולות מהירות';

  @override
  String dashboardMonthExpenses(String month) {
    return 'הוצאות · $month';
  }

  @override
  String get dashboardViewExpenses => 'כל ההוצאות';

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
}

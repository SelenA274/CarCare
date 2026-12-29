import 'dart:async';

/// Whether the app may show notifications (REM-FR-06).
enum NotificationPermission {
  /// Notifications are shown.
  granted,

  /// Not asked yet: the app can ask (in context, D6).
  notRequested,

  /// The user declined, or turned notifications off in the device
  /// settings. Only the settings can change it.
  denied,
}

/// The texts of one notification, in the app's language.
typedef NotificationTexts = ({String title, String body});

/// The texts of the notification channel shown in the device settings.
typedef NotificationChannelTexts = ({String name, String description});

/// The device's local notifications (REM-FR-03/04/05/06), behind an
/// interface so the logic is tested without a device.
///
/// Reminder notifications use ids from 0 to 2^31-1
/// (`ReminderSchedule.notificationId`); test notifications of the debug
/// switch (D9) use negative ids, so syncing reminders never touches them.
/// The Find My Car parking reminder uses the reserved negative id
/// `ParkingNotification.id`, outside the debug ids.
abstract interface class ReminderNotifier {
  /// Prepares the plugin and the device time zone. Called once at start;
  /// never throws (notifications are then unavailable, the in-app list
  /// still works).
  Future<void> initialize();

  /// Payloads of notifications tapped while the app is running.
  Stream<String> get taps;

  /// The payload of the notification that started the app, returned once.
  Future<String?> takeLaunchPayload();

  Future<NotificationPermission> permission();

  /// Shows the system permission dialog (Android 13+). Returns the
  /// permission afterwards.
  Future<NotificationPermission> requestPermission();

  /// Opens the app's notification settings, where a declined permission
  /// can be granted.
  Future<void> openSettings();

  /// Whether the in-app explanation before the system dialog was shown
  /// (D6): it is shown once, not each time a reminder is created.
  Future<bool> wasExplained();
  Future<void> markExplained();

  /// Whether notifications can be scheduled exactly (Android
  /// SCHEDULE_EXACT_ALARM, "Alarms & reminders"). Without it they are
  /// scheduled approximately and Android may deliver them up to an hour
  /// late.
  Future<bool> canScheduleExact();

  /// Opens the system screen where the user allows exact alarms; returns
  /// whether they are allowed afterwards.
  Future<bool> requestExactPermission();

  /// Whether the explanation of exact alarms was shown (once, in context).
  Future<bool> wasExactExplained();
  Future<void> markExactExplained();

  /// Ids of the notifications scheduled on the device.
  Future<Set<int>> pendingIds();

  /// Schedules a notification at [fireAt], local wall-clock time of the
  /// device. Scheduling an id that exists replaces it.
  ///
  /// [exact]: as an exact alarm. If exact alarms are no longer allowed it
  /// is scheduled approximately instead (fallback). Returns whether it was
  /// scheduled exactly.
  Future<bool> schedule({
    required int id,
    required DateTime fireAt,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    required bool exact,
    String? payload,
  });

  /// Shows a notification now (debug test switch only).
  Future<void> showNow({
    required int id,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    String? payload,
  });

  Future<void> cancel(int id);

  /// Removes every scheduled and shown notification (sign-out: no
  /// notification of one account is shown to another).
  Future<void> cancelAll();
}

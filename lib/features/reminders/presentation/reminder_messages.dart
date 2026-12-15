import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/reminder_notification_sync.dart';
import '../application/reminder_notifier.dart';
import '../domain/reminder.dart';
import '../domain/reminder_schedule.dart';

/// Texts and icons of reminders (REM, NFR-17).
extension ReminderMessages on AppLocalizations {
  String reminderTypeLabel(ReminderType type) => switch (type) {
    ReminderType.insurance => reminderTypeInsurance,
    ReminderType.license => reminderTypeLicense,
    ReminderType.nextService => reminderTypeNextService,
  };

  String reminderStateLabel(ReminderState state) => switch (state) {
    ReminderState.upcoming => reminderStateUpcoming,
    ReminderState.overdue => reminderStateOverdue,
    ReminderState.completed => reminderStateCompleted,
    ReminderState.disabled => reminderStateDisabled,
  };

  /// "Tomorrow", "In 5 days", "3 days overdue"; `null` when not relevant
  /// (completed or turned off).
  String? reminderTiming(Reminder reminder, DateTime today) {
    final state = reminder.stateOn(today);
    final days = CalendarDate.dateOnly(reminder.dueDate)
        .difference(CalendarDate.dateOnly(today))
        .inDays;
    return switch (state) {
      ReminderState.upcoming => reminderDaysLeft(days),
      ReminderState.overdue => reminderDaysOverdue(-days),
      _ => null,
    };
  }
}

IconData reminderTypeIcon(ReminderType type) => switch (type) {
  ReminderType.insurance => Icons.verified_user_outlined,
  ReminderType.license => Icons.badge_outlined,
  ReminderType.nextService => Icons.build_circle_outlined,
};

IconData reminderStateIcon(ReminderState state) => switch (state) {
  ReminderState.upcoming => Icons.schedule,
  ReminderState.overdue => Icons.warning_amber_rounded,
  ReminderState.completed => Icons.check_circle_outline,
  ReminderState.disabled => Icons.notifications_off_outlined,
};

/// Notification texts in the app's language. Only the vehicle's make and
/// model are shown, never the plate (NFR-05).
class LocalizedReminderNotificationTexts implements ReminderNotificationTexts {
  const LocalizedReminderNotificationTexts(this._l10n);

  final AppLocalizations _l10n;

  @override
  String get localeName => _l10n.localeName;

  @override
  NotificationChannelTexts get channel => (
    name: _l10n.notificationChannelName,
    description: _l10n.notificationChannelDescription,
  );

  @override
  NotificationTexts of(ReminderNotification n, Vehicle vehicle) {
    final today = n.moment == ReminderMoment.onDay;
    final title = switch (n.type) {
      ReminderType.insurance =>
        today
            ? _l10n.notificationInsuranceToday
            : _l10n.notificationInsuranceTomorrow,
      ReminderType.license =>
        today
            ? _l10n.notificationLicenseToday
            : _l10n.notificationLicenseTomorrow,
      ReminderType.nextService =>
        today
            ? _l10n.notificationServiceToday
            : _l10n.notificationServiceTomorrow,
    };
    return (title: title, body: _l10n.notificationBody(vehicle.displayName));
  }
}

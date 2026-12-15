import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import 'reminder.dart';

/// When a notification is shown for a reminder (REM-FR-03).
enum ReminderMoment {
  /// The day before the due date, at [ReminderSchedule.notifyHour].
  dayBefore,

  /// On the due date, at [ReminderSchedule.notifyHour].
  onDay,
}

/// One local notification for a reminder, at a local wall-clock time.
@immutable
class ReminderNotification {
  const ReminderNotification({
    required this.id,
    required this.ownerId,
    required this.vehicleId,
    required this.reminderId,
    required this.type,
    required this.dueDate,
    required this.moment,
    required this.fireAt,
  });

  /// The notification id: stable for the same reminder, due date and
  /// moment, so planning again never adds a duplicate (REM-FR-04).
  final int id;
  final String ownerId;
  final String vehicleId;
  final String reminderId;
  final ReminderType type;
  final DateTime dueDate;
  final ReminderMoment moment;

  /// Local date and time ([ReminderSchedule.notifyHour] o'clock, device
  /// time zone, OQ-09).
  final DateTime fireAt;

  /// Opens the reminder's details when the notification is tapped
  /// (REM-FR-05). Ids only: no plate, names or amounts.
  String get payload => ReminderPayload.encode(
    ownerId: ownerId,
    vehicleId: vehicleId,
    reminderId: reminderId,
  );

  @override
  bool operator ==(Object other) =>
      other is ReminderNotification &&
      other.id == id &&
      other.ownerId == ownerId &&
      other.vehicleId == vehicleId &&
      other.reminderId == reminderId &&
      other.type == type &&
      other.dueDate == dueDate &&
      other.moment == moment &&
      other.fireAt == fireAt;

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    vehicleId,
    reminderId,
    type,
    dueDate,
    moment,
    fireAt,
  );
}

/// The notification payload: which reminder to open.
abstract final class ReminderPayload {
  static const String _prefix = 'reminder';

  static String encode({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
  }) => [
    _prefix,
    ownerId,
    vehicleId,
    reminderId,
  ].map(Uri.encodeComponent).join('/');

  /// `null` for anything that is not a reminder payload.
  static ({String ownerId, String vehicleId, String reminderId})? decode(
    String? payload,
  ) {
    if (payload == null) return null;
    final parts = payload.split('/');
    if (parts.length != 4 || parts.first != _prefix) return null;
    try {
      final [_, owner, vehicle, reminder] = [
        for (final p in parts) Uri.decodeComponent(p),
      ];
      if (owner.isEmpty || vehicle.isEmpty || reminder.isEmpty) return null;
      return (ownerId: owner, vehicleId: vehicle, reminderId: reminder);
    } on ArgumentError {
      return null;
    }
  }
}

/// A reminder and whether its vehicle is active, as input for planning.
typedef ReminderOfVehicle = ({
  String ownerId,
  Reminder reminder,
  bool vehicleIsActive,
});

/// Plans the local notifications of reminders (REM-FR-03/04/07/10). Pure.
abstract final class ReminderSchedule {
  /// Notifications are shown at 09:00 device time (FR-021, OQ-09).
  static const int notifyHour = 9;

  /// The notifications that should be scheduled at [now] (local time):
  /// for each active reminder of an active vehicle, the day before and on
  /// the due date at [notifyHour], leaving out times that have passed.
  ///
  /// Nothing is planned for a completed or turned-off reminder, for an
  /// overdue one (REM-FR-07), or for a vehicle that is archived or being
  /// deleted (REM-FR-10).
  static List<ReminderNotification> plan(
    Iterable<ReminderOfVehicle> reminders, {
    required DateTime now,
  }) {
    final result = <ReminderNotification>[];
    for (final (:ownerId, :reminder, :vehicleIsActive) in reminders) {
      if (!vehicleIsActive || reminder.status != ReminderStatus.active) {
        continue;
      }
      final due = CalendarDate.dateOnly(reminder.dueDate);
      for (final moment in ReminderMoment.values) {
        final fireAt = fireTime(due, moment);
        if (!fireAt.isAfter(now)) continue;
        result.add(
          ReminderNotification(
            id: notificationId(
              ownerId: ownerId,
              vehicleId: reminder.vehicleId,
              reminderId: reminder.id,
              dueDate: due,
              moment: moment,
            ),
            ownerId: ownerId,
            vehicleId: reminder.vehicleId,
            reminderId: reminder.id,
            type: reminder.type,
            dueDate: due,
            moment: moment,
            fireAt: fireAt,
          ),
        );
      }
    }
    result.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    return result;
  }

  /// [notifyHour] o'clock local time on the due date, or the day before.
  /// `DateTime` normalizes the day (1 March − 1 day = 28/29 February).
  static DateTime fireTime(DateTime dueDate, ReminderMoment moment) => DateTime(
    dueDate.year,
    dueDate.month,
    dueDate.day - (moment == ReminderMoment.dayBefore ? 1 : 0),
    notifyHour,
  );

  /// A positive 31-bit id (Android notification ids are 32-bit ints)
  /// derived from the reminder, its due date and the moment (FNV-1a). A
  /// changed date gives new ids, so the old notifications are found as no
  /// longer wanted and cancelled (REM-FR-04).
  static int notificationId({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required DateTime dueDate,
    required ReminderMoment moment,
  }) {
    final key =
        '$ownerId/$vehicleId/$reminderId/'
        '${CalendarDate.format(dueDate)}/${moment.name}';
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}

/// What to change so the device's scheduled notifications match the plan.
@immutable
class NotificationChanges {
  const NotificationChanges({required this.cancel, required this.schedule});

  /// Compares the planned notifications with the ids already scheduled on
  /// the device. Scheduled ids that are no longer planned are cancelled;
  /// planned ones not scheduled yet are added. With [rescheduleAll] (e.g.
  /// the app language changed, so the texts differ) every planned
  /// notification is scheduled again: scheduling an id that exists
  /// replaces it.
  factory NotificationChanges.between({
    required List<ReminderNotification> planned,
    required Set<int> scheduledIds,
    bool rescheduleAll = false,
  }) {
    final plannedIds = {for (final n in planned) n.id};
    return NotificationChanges(
      cancel: scheduledIds.difference(plannedIds),
      schedule: [
        for (final n in planned)
          if (rescheduleAll || !scheduledIds.contains(n.id)) n,
      ],
    );
  }

  final Set<int> cancel;
  final List<ReminderNotification> schedule;

  bool get isEmpty => cancel.isEmpty && schedule.isEmpty;
}

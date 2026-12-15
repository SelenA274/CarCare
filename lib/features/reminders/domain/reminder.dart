import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';

/// Service Reminders (F6, REM): the Reminder entity of the master PRD §11.
///
/// Stored under the vehicle:
/// `users/{uid}/vehicles/{vehicleId}/reminders/{reminderId}`, one document
/// per source, so the same source never creates a second reminder:
///
/// * `insurance` and `license`: created automatically from the vehicle's
///   expiry dates (REM-FR-01), written together with the vehicle.
/// * `nextService_{recordId}`: accepted by the user after a periodic
///   service (REM-FR-02, FR-036).

/// What a reminder is about.
enum ReminderType {
  /// The vehicle's insurance expiry date.
  insurance,

  /// The vehicle's licence (annual registration) expiry date.
  license,

  /// The next periodic service, accepted after a periodic service.
  nextService,
}

/// The state stored with a reminder (master PRD Figure 3).
///
/// "Overdue" (past) is not stored: it follows from the date and is
/// computed when the reminder is shown ([Reminder.stateOn], D3), because
/// nothing runs on a server to change it when the date passes.
enum ReminderStatus {
  /// Notifications are scheduled; shown as upcoming or overdue.
  active,

  /// Marked as done (REM-FR-05).
  completed,

  /// Turned off by the user (REM-FR-01). Can be turned on again.
  cancelled,
}

/// How a reminder is shown on a given day (SCR-09 tabs, REM-FR-08).
enum ReminderState {
  /// Active and due today or later.
  upcoming,

  /// Active and its date has passed (REM-FR-07). No notification.
  overdue,

  /// Marked as done.
  completed,

  /// Turned off.
  disabled,
}

/// A reminder of one vehicle. Dates are calendar dates without a time of
/// day (OQ-09).
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.vehicleId,
    required this.type,
    required this.dueDate,
    required this.status,
    required this.sourceId,
    this.completedRecordId,
  });

  final String id;
  final String vehicleId;
  final ReminderType type;
  final DateTime dueDate;
  final ReminderStatus status;

  /// For [ReminderType.nextService], the periodic-service record that
  /// created it; for the vehicle dates, the vehicle field
  /// (`insuranceExpiry` / `licenseExpiry`).
  final String sourceId;

  /// The maintenance record saved when a next-service reminder was marked
  /// as done (REM-FR-05; at most one). The record may have been deleted
  /// later (D12).
  final String? completedRecordId;

  bool get isFromVehicleDate => type != ReminderType.nextService;

  ReminderState stateOn(DateTime today) => switch (status) {
    ReminderStatus.completed => ReminderState.completed,
    ReminderStatus.cancelled => ReminderState.disabled,
    ReminderStatus.active =>
      CalendarDate.dateOnly(dueDate).isBefore(CalendarDate.dateOnly(today))
          ? ReminderState.overdue
          : ReminderState.upcoming,
  };

  /// Whether "Mark as done" is offered: an active reminder, also when
  /// overdue.
  bool get canComplete => status == ReminderStatus.active;

  /// Whether the user can turn the reminder off.
  bool get canDisable => status == ReminderStatus.active;

  /// Whether the user can turn the reminder on again.
  bool get canEnable => status == ReminderStatus.cancelled;

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.vehicleId == vehicleId &&
      other.type == type &&
      other.dueDate == dueDate &&
      other.status == status &&
      other.sourceId == sourceId &&
      other.completedRecordId == completedRecordId;

  @override
  int get hashCode => Object.hash(
    id,
    vehicleId,
    type,
    dueDate,
    status,
    sourceId,
    completedRecordId,
  );
}

/// Document ids and sources of reminders.
abstract final class ReminderIds {
  static const String insurance = 'insurance';
  static const String license = 'license';
  static const String nextServicePrefix = 'nextService_';

  static const String insuranceSource = 'insuranceExpiry';
  static const String licenseSource = 'licenseExpiry';

  /// The single next-service reminder of the record [recordId].
  static String nextService(String recordId) => '$nextServicePrefix$recordId';

  /// The id of the reminder for a vehicle date.
  static String ofVehicleDate(ReminderType type) => switch (type) {
    ReminderType.insurance => insurance,
    ReminderType.license => license,
    ReminderType.nextService => throw ArgumentError.value(type, 'type'),
  };

  /// The vehicle field a vehicle-date reminder follows.
  static String sourceOfVehicleDate(ReminderType type) => switch (type) {
    ReminderType.insurance => insuranceSource,
    ReminderType.license => licenseSource,
    ReminderType.nextService => throw ArgumentError.value(type, 'type'),
  };

  static const List<ReminderType> vehicleDateTypes = [
    ReminderType.insurance,
    ReminderType.license,
  ];
}

/// The reminders of one vehicle grouped into the SCR-09 tabs (REM-FR-08).
///
/// Turned-off reminders stay visible in "Upcoming" (labelled as off), so
/// they can be turned on again; they are never overdue.
@immutable
class ReminderLists {
  const ReminderLists._({
    required this.upcoming,
    required this.overdue,
    required this.completed,
  });

  factory ReminderLists.of(Iterable<Reminder> reminders, DateTime today) {
    final upcoming = <Reminder>[];
    final overdue = <Reminder>[];
    final completed = <Reminder>[];
    for (final r in reminders) {
      switch (r.stateOn(today)) {
        case ReminderState.upcoming:
        case ReminderState.disabled:
          upcoming.add(r);
        case ReminderState.overdue:
          overdue.add(r);
        case ReminderState.completed:
          completed.add(r);
      }
    }
    int soonestFirst(Reminder a, Reminder b) {
      final byDate = a.dueDate.compareTo(b.dueDate);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    }

    // Active reminders before turned-off ones, each by date.
    upcoming.sort((a, b) {
      final off =
          (a.status == ReminderStatus.cancelled ? 1 : 0) -
          (b.status == ReminderStatus.cancelled ? 1 : 0);
      return off != 0 ? off : soonestFirst(a, b);
    });
    overdue.sort(soonestFirst); // the longest overdue first
    completed.sort((a, b) => soonestFirst(b, a)); // the latest first
    return ReminderLists._(
      upcoming: List.unmodifiable(upcoming),
      overdue: List.unmodifiable(overdue),
      completed: List.unmodifiable(completed),
    );
  }

  final List<Reminder> upcoming;
  final List<Reminder> overdue;
  final List<Reminder> completed;

  /// For the dashboard (REM-FR-09): every overdue reminder, then the
  /// [maxUpcoming] nearest active upcoming ones (D10).
  List<Reminder> forDashboard({int maxUpcoming = 3}) => [
    ...overdue,
    ...upcoming
        .where((r) => r.status == ReminderStatus.active)
        .take(maxUpcoming),
  ];
}

/// What to write to keep a vehicle-date reminder in step with the vehicle
/// (REM-FR-01, REM-FR-04, D4).
enum VehicleDateReminderAction { none, create, update, delete }

/// The stored part of a vehicle-date reminder needed to plan a change.
typedef StoredVehicleDateReminder = ({
  DateTime? dueDate,
  ReminderStatus? status,
});

/// Decides how a vehicle-date reminder follows the vehicle's date. Pure;
/// used when the vehicle is saved and by the backfill.
@immutable
class VehicleDateReminderPlan {
  const VehicleDateReminderPlan._(this.action, {this.dueDate, this.status});

  /// [date] is the vehicle's date (`null` when not set); [existing] the
  /// stored reminder (`null` when there is none).
  ///
  /// * No date: the reminder is deleted (or nothing to do).
  /// * No reminder yet: one is created, active. A date that has already
  ///   passed makes it overdue at once (REM-FR-07).
  /// * Same date: nothing changes, whatever the status (a turned-off or
  ///   completed reminder stays so).
  /// * New date: the reminder follows it. A completed reminder becomes
  ///   active again (a new period); a turned-off one stays off (D4).
  factory VehicleDateReminderPlan.of({
    required DateTime? date,
    required StoredVehicleDateReminder? existing,
  }) {
    if (date == null) {
      return existing == null
          ? const VehicleDateReminderPlan._(VehicleDateReminderAction.none)
          : const VehicleDateReminderPlan._(VehicleDateReminderAction.delete);
    }
    final day = CalendarDate.dateOnly(date);
    final stored = existing?.dueDate;
    final status = existing?.status;
    if (existing == null || stored == null || status == null) {
      return VehicleDateReminderPlan._(
        existing == null
            ? VehicleDateReminderAction.create
            : VehicleDateReminderAction.update,
        dueDate: day,
        status: ReminderStatus.active,
      );
    }
    if (CalendarDate.dateOnly(stored) == day) {
      return const VehicleDateReminderPlan._(VehicleDateReminderAction.none);
    }
    return VehicleDateReminderPlan._(
      VehicleDateReminderAction.update,
      dueDate: day,
      status: status == ReminderStatus.completed
          ? ReminderStatus.active
          : status,
    );
  }

  final VehicleDateReminderAction action;

  /// The due date to store ([VehicleDateReminderAction.create] / `update`).
  final DateTime? dueDate;

  /// The status to store ([VehicleDateReminderAction.create] / `update`).
  final ReminderStatus? status;

  bool get changesSomething => action != VehicleDateReminderAction.none;
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/reminder.dart';
import '../domain/reminder_repository.dart';

/// Creates the insurance and licence reminders of vehicles saved before
/// Service Reminders existed, or edited by an older version of the app
/// (REM-FR-01, D2).
///
/// Runs in the background whenever the vehicle list changes. Each active
/// vehicle is checked once per session and set of dates: its reminders are
/// read once, and something is written only when they differ from the
/// vehicle's dates. A failure is silent (nothing is shown as saved) and
/// the vehicle is checked again on the next change.
class VehicleReminderBackfill {
  VehicleReminderBackfill(this._reminders);

  final ReminderRepository _reminders;

  /// `vehicleId|insurance|license` of vehicles already in step.
  final Set<String> _checked = {};
  final Set<String> _running = {};

  /// Checks every active vehicle in [vehicles] not checked yet.
  Future<void> run(String ownerId, Iterable<Vehicle> vehicles) => Future.wait([
    for (final v in vehicles)
      if (v.isActive) _check(ownerId, v),
  ]);

  Future<void> _check(String ownerId, Vehicle vehicle) async {
    final key = _keyOf(vehicle);
    if (_checked.contains(key) || !_running.add(vehicle.id)) return;
    try {
      final reminders = await _reminders
          .watchReminders(ownerId, vehicle.id)
          .first;
      if (needsSync(vehicle, reminders)) {
        await _reminders.syncVehicleDateReminders(
          ownerId: ownerId,
          vehicleId: vehicle.id,
        );
      }
      _checked.add(key);
    } catch (error) {
      if (kDebugMode) {
        // Never logs ids or dates (NFR-05).
        debugPrint(
          '[CarCare][reminders] backfill failed: ${error.runtimeType}',
        );
      }
    } finally {
      _running.remove(vehicle.id);
    }
  }

  static String _keyOf(Vehicle v) {
    String day(DateTime? d) => d == null ? '' : CalendarDate.format(d);
    return '${v.id}|${day(v.details.insuranceExpiry)}|'
        '${day(v.details.licenseExpiry)}';
  }

  /// Whether the stored [reminders] of [vehicle] differ from what its
  /// dates require. Pure.
  static bool needsSync(Vehicle vehicle, List<Reminder> reminders) {
    for (final type in ReminderIds.vehicleDateTypes) {
      final id = ReminderIds.ofVehicleDate(type);
      Reminder? stored;
      for (final r in reminders) {
        if (r.id == id) stored = r;
      }
      final date = switch (type) {
        ReminderType.insurance => vehicle.details.insuranceExpiry,
        _ => vehicle.details.licenseExpiry,
      };
      final plan = VehicleDateReminderPlan.of(
        date: date != null && CalendarDate.isSupported(date) ? date : null,
        existing: stored == null
            ? null
            : (dueDate: stored.dueDate, status: stored.status),
      );
      if (plan.changesSomething) return true;
    }
    return false;
  }

  /// Forgets what was checked (sign-out).
  void clear() {
    _checked.clear();
  }
}

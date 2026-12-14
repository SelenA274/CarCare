import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../vehicles/domain/vehicle.dart';
import '../domain/reminder.dart';
import '../domain/reminder_repository.dart';
import '../domain/reminder_schedule.dart';
import 'reminder_notifier.dart';

/// The texts of reminder notifications in the app's language.
abstract interface class ReminderNotificationTexts {
  /// Changing language schedules every notification again with new texts.
  String get localeName;
  NotificationChannelTexts get channel;
  NotificationTexts of(ReminderNotification notification, Vehicle vehicle);
}

/// Keeps the notifications scheduled on the device in step with the
/// signed-in user's reminders (REM-FR-03/04/07/10).
///
/// Follows the reminders of every active vehicle. Whenever something
/// changes (a reminder is created, its date changes, it is completed or
/// turned off, a vehicle is archived or deleted) it plans the
/// notifications again ([ReminderSchedule.plan]) and applies only the
/// difference: no duplicates, and nothing left for an old date
/// ([NotificationChanges]).
///
/// Nothing is changed while a vehicle's reminders are still loading or
/// failed to load, so a network problem never cancels notifications.
///
/// Notifications are scheduled exactly when the user allows exact alarms,
/// otherwise approximately. When that permission changes (checked on each
/// sync: app start, foreground, any reminder change) every notification is
/// scheduled again in the new mode, under the same ids: no duplicates.
class ReminderNotificationSync {
  ReminderNotificationSync({
    required this._reminders,
    required this._notifier,
    required this.ownerId,
    DateTime Function()? clock,
    this.debounce = const Duration(milliseconds: 300),
  }) : _clock = clock ?? DateTime.now;

  final ReminderRepository _reminders;
  final ReminderNotifier _notifier;
  final String ownerId;
  final DateTime Function() _clock;
  final Duration debounce;

  final Map<String, Vehicle> _vehicles = {};
  final Map<String, StreamSubscription<List<Reminder>>> _subscriptions = {};
  final Map<String, List<Reminder>> _loaded = {};
  final Set<String> _failed = {};
  bool _hasVehicles = false;

  ReminderNotificationTexts? _texts;
  String? _appliedLocale;
  bool? _appliedExact;

  Timer? _timer;
  bool _applying = false;
  bool _again = false;
  bool _disposed = false;
  Completer<void>? _idle;

  /// Follows the reminders of [active] vehicles; the others' notifications
  /// are cancelled (REM-FR-10). Call with the full list each time it
  /// changes, once it has loaded.
  void updateVehicles(Iterable<Vehicle> active) {
    if (_disposed) return;
    _hasVehicles = true;
    final next = {
      for (final v in active)
        if (v.isActive) v.id: v,
    };
    for (final id in _vehicles.keys.toList()) {
      if (!next.containsKey(id)) {
        _subscriptions.remove(id)?.cancel();
        _loaded.remove(id);
        _failed.remove(id);
      }
    }
    _vehicles
      ..clear()
      ..addAll(next);
    for (final id in next.keys) {
      _subscriptions[id] ??= _reminders
          .watchReminders(ownerId, id)
          .listen(
            (reminders) {
              _loaded[id] = reminders;
              _failed.remove(id);
              _scheduleApply();
            },
            onError: (Object _) {
              _failed.add(id);
            },
          );
    }
    _scheduleApply();
  }

  /// Sets the notification texts; a new language reschedules everything.
  void updateTexts(ReminderNotificationTexts texts) {
    if (_disposed) return;
    _texts = texts;
    _scheduleApply();
  }

  /// Plans again now (e.g. when the app returns to the foreground).
  void refresh() => _scheduleApply();

  /// Completes when no change is pending (tests).
  Future<void> get idle async {
    while (_timer != null || _applying) {
      await (_idle ??= Completer<void>()).future;
    }
  }

  void _scheduleApply() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(debounce, () {
      _timer = null;
      unawaited(_apply());
    });
  }

  bool get _isComplete =>
      _hasVehicles &&
      _failed.isEmpty &&
      _vehicles.keys.every(_loaded.containsKey);

  Future<void> _apply() async {
    if (_applying) {
      _again = true;
      return;
    }
    _applying = true;
    try {
      do {
        _again = false;
        await _applyOnce();
      } while (_again && !_disposed);
    } catch (e) {
      // Never logs reminder data (NFR-05). Retried on the next change.
      if (kDebugMode) {
        debugPrint('[CarCare][reminders] sync failed: ${e.runtimeType}');
      }
    } finally {
      _applying = false;
      if (_timer == null) {
        _idle?.complete();
        _idle = null;
      }
    }
  }

  Future<void> _applyOnce() async {
    final texts = _texts;
    if (texts == null || !_isComplete || _disposed) return;
    final planned = ReminderSchedule.plan([
      for (final MapEntry(key: id, value: reminders) in _loaded.entries)
        for (final r in reminders)
          (
            ownerId: ownerId,
            reminder: r,
            vehicleIsActive: _vehicles[id]?.isActive ?? false,
          ),
    ], now: _clock());
    final exact = await _notifier.canScheduleExact();
    final scheduled = {
      for (final id in await _notifier.pendingIds())
        if (id >= 0) id,
    };
    final changes = NotificationChanges.between(
      planned: planned,
      scheduledIds: scheduled,
      // The first sync of a session and a language change rewrite the
      // texts (e.g. a renamed vehicle, or Hebrew → English); a change of
      // the exact-alarm permission reschedules in the new mode.
      rescheduleAll:
          _appliedLocale != texts.localeName || _appliedExact != exact,
    );
    var appliedExact = exact;
    for (final id in changes.cancel) {
      if (_disposed) return;
      await _notifier.cancel(id);
    }
    for (final n in changes.schedule) {
      if (_disposed) return;
      final vehicle = _vehicles[n.vehicleId];
      if (vehicle == null) continue;
      final wasExact = await _notifier.schedule(
        id: n.id,
        fireAt: n.fireAt,
        texts: texts.of(n, vehicle),
        channel: texts.channel,
        exact: exact,
        payload: n.payload,
      );
      // Revoked meanwhile: approximate (fallback); all again next sync.
      if (exact && !wasExact) appliedExact = false;
    }
    _appliedLocale = texts.localeName;
    _appliedExact = appliedExact == exact ? exact : null;
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    for (final s in _subscriptions.values) {
      s.cancel();
    }
    _subscriptions.clear();
    _idle?.complete();
    _idle = null;
  }
}

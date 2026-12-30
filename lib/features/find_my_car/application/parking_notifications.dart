import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../reminders/application/reminder_notifier.dart';
import '../domain/parking_notification.dart';
import '../domain/parking_spot.dart';

/// The texts of the parking reminder in the app's language. They never
/// contain the location or the note (FMC-NFR-05).
abstract interface class ParkingNotificationTexts {
  NotificationChannelTexts get channel;

  /// The reminder [minutesBefore] the parking ends.
  NotificationTexts reminder(int minutesBefore);
}

/// Keeps the single parking reminder on this device in step with the spot
/// (FMC-FR-06, FR-07, FR-14), with the existing [ReminderNotifier] and the
/// reserved [ParkingNotification.id].
///
/// The reminder is scheduled only on the device where the user selected it
/// ([selectedHere] writes the account's [ParkingReminderMarker]), only
/// while the spot still has that schedule, the reminder time is ahead and
/// notifications are allowed. Anything else cancels it, except a reminder
/// already due for an unchanged spot, which stays on screen. [sync] is
/// called
/// with every spot the server confirms, so a change, a replacement or
/// "Found" on any device cancels an outdated reminder here, and signing in
/// again on this device restores it.
///
/// Operations run one at a time, in order.
class ParkingNotifications {
  ParkingNotifications({
    required this._notifier,
    required this._markers,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ReminderNotifier _notifier;
  final ParkingReminderMarkers _markers;
  final DateTime Function() _clock;

  ParkingNotificationTexts? _texts;
  ({String ownerId, ParkingSpot? spot})? _last;
  Future<void> _queue = Future.value();
  bool _closed = false;
  bool _paused = false;

  /// No reminder may be scheduled now.
  bool get _stopped => _closed || _paused;

  /// The session ended (sign-out or another account): nothing queued is
  /// scheduled any more, so no reminder of this account is set after the
  /// sign-out cancelled them (REM-FR-11). The marker stays, so signing in
  /// again on this device restores the reminder (FMC-FR-14).
  void close() => _closed = true;

  /// Account deletion is running: like [close], until [resume]. [clear]
  /// still runs.
  void pause() => _paused = true;

  /// Account deletion failed: the account still exists, so its reminder is
  /// kept in step again, from the controller's next [sync].
  void resume() => _paused = false;

  /// Sets the texts; the reminder is scheduled again with them.
  void updateTexts(ParkingNotificationTexts texts) {
    if (_stopped) return;
    _texts = texts;
    final last = _last;
    if (last != null) unawaited(sync(last.ownerId, last.spot));
  }

  /// Whether the device will show the reminder (FMC-FR-07: without it the
  /// end time is still saved and the user is told).
  Future<NotificationPermission> permission() =>
      _guard('permission', _notifier.permission, NotificationPermission.denied);

  /// Asks for the permission when it was not asked yet (PRD §9.3: when the
  /// user sets a reminder); returns it afterwards.
  Future<NotificationPermission> requestPermissionIfNeeded() =>
      _guard('request', () async {
        final current = await _notifier.permission();
        return current == NotificationPermission.notRequested
            ? _notifier.requestPermission()
            : current;
      }, NotificationPermission.denied);

  /// The user selected [spot]'s end time and reminder on this device and
  /// the server confirmed it: the reminder moves to this device, or is
  /// removed when [spot] has none.
  Future<void> selectedHere(String ownerId, ParkingSpot spot) =>
      _enqueue('select', () async {
        final previous = await _markers.read(ownerId);
        final marker = ParkingReminderMarker.of(spot);
        if (marker == null) {
          await _markers.clear(ownerId);
        } else {
          await _markers.write(ownerId, marker);
        }
        // Saved again with the same schedule (a note edit): a reminder
        // already shown stays; a new schedule replaces the old one.
        await _apply(
          ownerId,
          spot,
          keepDue: marker != null && marker == previous,
        );
      });

  /// The spot as the server confirmed it; `null` when there is none.
  Future<void> sync(String ownerId, ParkingSpot? spot) =>
      _enqueue('sync', () => _apply(ownerId, spot));

  /// Removes the reminder and the account's marker (account deletion);
  /// also while paused. Unlike the other operations it reports a failure,
  /// so the deletion is not reported as complete.
  Future<void> clear(String ownerId) {
    final done = _queue.then((_) async {
      _last = null;
      await _markers.clear(ownerId);
      await _notifier.cancel(ParkingNotification.id);
    });
    _queue = done.catchError((Object _) {});
    return done;
  }

  /// Completes when every queued operation has finished (tests).
  Future<void> get idle => _queue;

  Future<void> _apply(
    String ownerId,
    ParkingSpot? spot, {
    bool keepDue = true,
  }) async {
    _last = (ownerId: ownerId, spot: spot);
    final marker = await _markers.read(ownerId);
    if (spot == null || (marker != null && !marker.isFor(spot))) {
      // Found, or replaced: this marker can never apply again.
      if (marker != null) await _markers.clear(ownerId);
      return _notifier.cancel(ParkingNotification.id);
    }
    final fireAt = spot.reminderAt;
    // Due already, for the schedule it was set for: it has been shown, or
    // an approximate alarm is about to show it a little late. Cancelling
    // would take it off the screen, so it stays until the user dismisses
    // it or the spot changes. Nothing is scheduled for a past time.
    if (keepDue &&
        marker != null &&
        marker.matches(spot) &&
        fireAt != null &&
        !fireAt.isAfter(_clock())) {
      return;
    }
    final texts = _texts;
    final wanted =
        marker != null &&
        marker.matches(spot) &&
        fireAt != null &&
        fireAt.isAfter(_clock()) &&
        await _notifier.permission() == NotificationPermission.granted;
    if (!wanted) return _notifier.cancel(ParkingNotification.id);
    // Without texts yet, scheduled once they are set (updateTexts).
    if (texts == null) return;
    final exact = await _notifier.canScheduleExact();
    // Checked right before the call: a sign-out or account deletion that
    // started meanwhile schedules nothing.
    if (_stopped) return;
    await _notifier.schedule(
      id: ParkingNotification.id,
      fireAt: fireAt,
      texts: texts.reminder(spot.reminderMinutes!),
      channel: texts.channel,
      exact: exact,
      payload: ParkingNotification.payload(ownerId),
    );
    // Stopped while the plugin was scheduling (it prepares the channel
    // first): its "cancel all" may have run before this reminder was set,
    // so it is cancelled again, after it (REM-FR-11).
    if (_stopped) await _notifier.cancel(ParkingNotification.id);
  }

  Future<void> _enqueue(String operation, Future<void> Function() action) =>
      _queue = _queue.then(
        (_) => _stopped ? null : _guard(operation, action, null),
      );

  /// Never fails: the spot is saved whatever happens to the notification.
  static Future<T> _guard<T>(
    String operation,
    Future<T> Function() action,
    T fallback,
  ) async {
    try {
      return await action();
    } catch (error) {
      // Never logs the spot, the note or the account (FMC-NFR-05).
      if (kDebugMode) {
        debugPrint(
          '[CarCare][parking] notification $operation failed: '
          '${error.runtimeType}',
        );
      }
      return fallback;
    }
  }
}

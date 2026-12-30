import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../reminders/application/reminder_notifier.dart';
import '../application/parking_notifications.dart';
import '../domain/parking_validators.dart';

/// Parking texts in the app's language (FMC §8.4: times in the language's
/// format).
extension ParkingTexts on AppLocalizations {
  /// The time left, rounded up to the minute, so the last seconds still
  /// show "1 min" rather than "0 min".
  String parkingDuration(Duration left) {
    final minutes = (left.inSeconds / 60).ceil();
    final hours = minutes ~/ 60;
    return hours == 0
        ? parkingDurationMinutes(minutes)
        : parkingDurationHoursMinutes(hours, minutes % 60);
  }

  /// The time left as a running clock: "1:24:37", or "24:37" under an hour.
  /// From a day up the seconds say nothing, so it is [parkingDuration].
  String parkingCountdown(Duration left) {
    final seconds = (left.inMilliseconds / 1000).ceil();
    if (seconds >= Duration.secondsPerDay) return parkingDuration(left);
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = seconds ~/ 3600;
    final minutes = seconds ~/ 60 % 60;
    return ltr(
      hours == 0
          ? '${two(minutes)}:${two(seconds % 60)}'
          : '$hours:${two(minutes)}:${two(seconds % 60)}',
    );
  }

  /// The end time; with the date when it is not on [now]'s day.
  String parkingEndTime(DateTime end, DateTime now) =>
      parkingEndsAt(parkingDateTime(end, now));

  /// [time] as a time of day, with the date when it is not on [now]'s day
  /// (FMC §8.4: in the language's format).
  String parkingDateTime(DateTime time, DateTime now) {
    final sameDay =
        time.year == now.year && time.month == now.month && time.day == now.day;
    final format = sameDay
        ? DateFormat.Hm(localeName)
        : DateFormat.MMMd(localeName).add_Hm();
    return format.format(time);
  }

  /// A straight-line distance: metres under 1,000 m, then kilometres with
  /// one decimal (FMC §8.4).
  String parkingDistanceText(double meters) {
    if (meters < 999.5) return parkingMeters(ltr('${meters.round()}'));
    final km = NumberFormat('0.0', localeName).format(meters / 1000);
    return parkingKilometers(ltr(km));
  }

  /// Why walking directions did not open, or `null` (FMC-FR-10).
  String? parkingNavigateError(LinkResult result) => switch (result) {
    LinkResult.opened => null,
    LinkResult.offline => parkingNavigateOffline,
    LinkResult.failed => parkingNavigateFailed,
  };

  /// The message of an end time or reminder error, or `null`.
  String? parkingScheduleError(ParkingFieldError? error) => switch (error) {
    ParkingFieldError.endTimeInPast => parkingEndTimeInPast,
    ParkingFieldError.reminderPassed => parkingReminderPassed,
    _ => null,
  };

  /// The message of a note error, or `null`.
  String? parkingNoteError(ParkingFieldError? error) => switch (error) {
    ParkingFieldError.noteRequired => parkingNoteRequired,
    ParkingFieldError.noteTooLong => parkingNoteTooLong,
    _ => null,
  };
}

/// The parking reminder's texts in the app's language. The reminder uses
/// the existing reminders channel, with the same name and description as
/// the service reminders. Neither text contains the location or the note
/// (FMC-NFR-05).
class LocalizedParkingNotificationTexts implements ParkingNotificationTexts {
  const LocalizedParkingNotificationTexts(this._l10n);

  final AppLocalizations _l10n;

  @override
  NotificationChannelTexts get channel => (
    name: _l10n.notificationChannelName,
    description: _l10n.notificationChannelDescription,
  );

  @override
  NotificationTexts reminder(int minutesBefore) => (
    title: _l10n.parkingNotificationTitle,
    body: _l10n.parkingNotificationBody(minutesBefore),
  );
}

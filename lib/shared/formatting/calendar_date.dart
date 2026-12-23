/// Calendar dates without a time of day, stored as `YYYY-MM-DD` strings.
///
/// Records (maintenance, expenses) are tied to a day, not to an instant, so
/// storing a plain date avoids time-zone shifts. The same format is used for
/// vehicle dates (GAR). Refuels and charges add a local time of day, stored
/// separately as `HH:MM`.
abstract final class CalendarDate {
  static final RegExp _pattern = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$');

  /// [value] at local midnight.
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Today at local midnight. [now] is injectable for tests.
  static DateTime today([DateTime? now]) => dateOnly(now ?? DateTime.now());

  static String format(DateTime date) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${two(date.month)}-${two(date.day)}';
  }

  /// The earliest year of a record date. `firestore.rules`
  /// (isCalendarDate) accepts the same range, so every stored date can be
  /// read back.
  static const int minYear = 1900;

  /// The latest year that fits `YYYY`.
  static const int maxYear = 9999;

  /// Whether [date] is in the range a record date can be stored with.
  static bool isSupported(DateTime date) =>
      date.year >= minYear && date.year <= maxYear;

  /// Parses `YYYY-MM-DD`; `null` for anything else, for impossible dates
  /// (2026-02-31, 2025-02-29, month 13, day 00) and for years outside
  /// [minYear]–[maxYear] (e.g. 0000).
  static DateTime? parse(Object? value) {
    if (value is! String) return null;
    final match = _pattern.firstMatch(value);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (year < minYear || year > maxYear) return null;
    if (month < 1 || month > 12 || day < 1) return null;
    final date = DateTime(year, month, day);
    // Rejects impossible dates such as 2026-02-31 (DateTime rolls over).
    if (date.month != month || date.day != day) return null;
    return date;
  }

  static final RegExp _timePattern = RegExp(
    r'^([01][0-9]|2[0-3]):([0-5][0-9])$',
  );

  /// The local time of day of [value] as `HH:MM`. Refuels and charges
  /// store it next to their `YYYY-MM-DD` date.
  static String formatTime(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}';
  }

  /// The local date and time stored as [date] (`YYYY-MM-DD`) and [time]
  /// (`HH:MM`); `null` when either is invalid.
  static DateTime? parseDateTime(Object? date, Object? time) {
    final day = parse(date);
    final match = time is String ? _timePattern.firstMatch(time) : null;
    if (day == null || match == null) return null;
    return DateTime(
      day.year,
      day.month,
      day.day,
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
    );
  }

  /// [value] truncated to the minute.
  static DateTime toMinute(DateTime value) =>
      DateTime(value.year, value.month, value.day, value.hour, value.minute);

  /// [date] plus [months] calendar months. The day is clamped to the last
  /// day of the target month (31 Aug + 6 months = 28/29 Feb).
  static DateTime addMonths(DateTime date, int months) {
    final firstOfTarget = DateTime(date.year, date.month + months);
    final lastDay = DateTime(
      firstOfTarget.year,
      firstOfTarget.month + 1,
      0,
    ).day;
    return DateTime(
      firstOfTarget.year,
      firstOfTarget.month,
      date.day > lastDay ? lastDay : date.day,
    );
  }

  /// Whether [date] falls in [year]/[month].
  static bool isInMonth(DateTime date, int year, int month) =>
      date.year == year && date.month == month;
}

/// An inclusive range of calendar days.
class CalendarRange {
  CalendarRange(DateTime start, DateTime end)
    : start = CalendarDate.dateOnly(start),
      end = CalendarDate.dateOnly(end) {
    if (this.end.isBefore(this.start)) {
      throw ArgumentError('end is before start');
    }
  }

  /// The whole calendar month of [year]/[month].
  factory CalendarRange.month(int year, int month) =>
      CalendarRange(DateTime(year, month), DateTime(year, month + 1, 0));

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) {
    final d = CalendarDate.dateOnly(date);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

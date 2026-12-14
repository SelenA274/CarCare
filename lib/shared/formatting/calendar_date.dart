/// Calendar dates without a time of day, stored as `YYYY-MM-DD` strings.
///
/// Records (maintenance, refuelling, expenses) are tied to a day, not to an
/// instant, so storing a plain date avoids time-zone shifts. The same format
/// is used for vehicle dates (F1).
abstract final class CalendarDate {
  static final RegExp _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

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

  /// Parses `YYYY-MM-DD`; `null` for anything else.
  static DateTime? parse(Object? value) {
    if (value is! String) return null;
    final match = _pattern.firstMatch(value);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    // Rejects impossible dates such as 2026-02-31.
    if (date.month != month || date.day != day) return null;
    return date;
  }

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

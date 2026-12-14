import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Locale-aware formatting for records: dates, ₪ amounts, litres and
/// consumption (NFR-17). Numbers are wrapped as left-to-right isolates by
/// the widgets that place them inside Hebrew text.
extension RecordFormats on AppLocalizations {
  /// "14 Dec 2026" / "14 בדצמ׳ 2026".
  String formatDate(DateTime date) => DateFormat.yMMMd(localeName).format(date);

  /// "December 2026" / "דצמבר 2026".
  String formatMonth(int year, int month) =>
      DateFormat.yMMMM(localeName).format(DateTime(year, month));

  /// ₪ in the interface language's format, always with agorot:
  /// "₪1,234.50" (EN), "\u200F1,234.50 \u200F₪" (HE).
  String formatMoney(int agorot) => NumberFormat.currency(
    locale: localeName,
    symbol: '\u20AA',
    decimalDigits: 2,
  ).format(agorot / 100);

  /// "40.5 L".
  String formatLiters(double liters) => litersValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 2,
    ).format(liters).replaceFirst(RegExp(r'[.,]00$'), ''),
  );

  /// "14.2 km/L".
  String formatKmPerLiter(double value) => kmPerLiterValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 1,
    ).format(value),
  );

  /// "1,234 km".
  String formatKm(int km) =>
      vehicleOdometerValue(NumberFormat.decimalPattern(localeName).format(km));

  /// "+4.2%" / "−3.1%".
  String formatPercentChange(double percent) {
    final text = NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 1,
    ).format(percent.abs());
    return percent >= 0 ? '+$text%' : '\u2212$text%';
  }
}

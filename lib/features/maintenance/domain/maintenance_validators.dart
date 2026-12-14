import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../../shared/formatting/text_limit.dart';
import 'maintenance_record.dart';

/// Field errors of the maintenance form (MNT-FR-02, MNT-FR-04).
enum MaintenanceFieldError {
  typeRequired,
  dateRequired,

  /// A maintenance event is recorded after it happened.
  dateInFuture,

  /// Outside the supported calendar range (CalendarDate.minYear …).
  dateInvalid,
  odometerInvalid,
  odometerTooLarge,
  costInvalid,

  /// More than 2 decimal places (agorot).
  costTooManyDecimals,
  costNegative,
  costTooLarge,

  /// Longer than [MaintenanceValidators.descriptionMaxLength] as the server
  /// counts it (see TextLimit).
  descriptionTooLong,
}

/// Pure validation and parsing for the maintenance form. The same limits
/// are enforced by `firestore.rules`.
abstract final class MaintenanceValidators {
  static const int descriptionMaxLength = 500;
  static const int odometerMaxKm = 2000000;
  static const int odometerMaxLength = 7;

  static final RegExp _digits = RegExp(r'^[0-9]+$');

  static MaintenanceFieldError? type(MaintenanceEventType? value) =>
      value == null ? MaintenanceFieldError.typeRequired : null;

  static MaintenanceFieldError? date(DateTime? value, {DateTime? now}) {
    if (value == null) return MaintenanceFieldError.dateRequired;
    if (!CalendarDate.isSupported(value)) {
      return MaintenanceFieldError.dateInvalid;
    }
    if (CalendarDate.dateOnly(value).isAfter(CalendarDate.today(now))) {
      return MaintenanceFieldError.dateInFuture;
    }
    return null;
  }

  /// Optional; at most [descriptionMaxLength] UTF-16 code units once
  /// trimmed, the unit `firestore.rules` counts.
  static MaintenanceFieldError? description(String? value) =>
      TextLimit.fits(value, descriptionMaxLength)
      ? null
      : MaintenanceFieldError.descriptionTooLong;

  /// Optional whole number of km.
  static MaintenanceFieldError? odometer(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (!_digits.hasMatch(text)) return MaintenanceFieldError.odometerInvalid;
    if (int.parse(text) > odometerMaxKm) {
      return MaintenanceFieldError.odometerTooLarge;
    }
    return null;
  }

  /// Optional cost in ₪ with up to 2 decimals; 0 is allowed (e.g. a
  /// warranty repair).
  static MaintenanceFieldError? cost(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    return switch (Money.parse(text, allowZero: true).error) {
      null || DecimalInputError.required => null,
      DecimalInputError.tooManyDecimals =>
        MaintenanceFieldError.costTooManyDecimals,
      DecimalInputError.negative ||
      DecimalInputError.notPositive => MaintenanceFieldError.costNegative,
      DecimalInputError.tooLarge => MaintenanceFieldError.costTooLarge,
      DecimalInputError.invalid => MaintenanceFieldError.costInvalid,
    };
  }

  /// Builds the details from validated form values.
  static MaintenanceDetails buildDetails({
    required MaintenanceEventType type,
    required DateTime date,
    required String odometer,
    required String description,
    required String cost,
  }) {
    final odo = odometer.trim();
    final text = description.trim();
    final costText = cost.trim();
    return MaintenanceDetails(
      type: type,
      date: CalendarDate.dateOnly(date),
      odometerKm: odo.isEmpty ? null : int.parse(odo),
      description: text.isEmpty ? null : text,
      costAgorot: costText.isEmpty
          ? null
          : Money.parse(costText, allowZero: true).value,
    );
  }
}

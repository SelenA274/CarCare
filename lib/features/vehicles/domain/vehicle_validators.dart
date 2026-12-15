import 'vehicle.dart';

/// Field-level validation errors of SCR-04 (GAR-FR-02, GAR-FR-06).
enum VehicleFieldError {
  makeRequired,
  modelRequired,
  yearRequired,

  /// Not a four-digit year, or outside [VehicleValidators.minYear] to next
  /// year (a model year can be one year ahead).
  yearInvalid,

  /// Not a whole number.
  odometerInvalid,

  /// Negative odometer (GAR-FR-06, GAR-AC-05).
  odometerNegative,
}

/// Pure validation and parsing for the vehicle form.
///
/// Returns `null` when the value is valid. The same limits are enforced by
/// the Firestore rules, so an invalid record cannot be stored by any client.
abstract final class VehicleValidators {
  /// Input-length limits. They protect storage and layout and are not
  /// business rules: the PRD sets no length for these fields.
  static const int makeMaxLength = 50;
  static const int modelMaxLength = 50;
  static const int licensePlateMaxLength = 20;
  static const int yearLength = 4;
  static const int odometerMaxLength = 9;

  static final RegExp _year = RegExp(r'^[1-9][0-9]{3}$');
  static final RegExp _integer = RegExp(r'^-?[0-9]+$');

  static VehicleFieldError? make(String? value) =>
      (value ?? '').trim().isEmpty ? VehicleFieldError.makeRequired : null;

  static VehicleFieldError? model(String? value) =>
      (value ?? '').trim().isEmpty ? VehicleFieldError.modelRequired : null;

  /// The earliest manufacturing year accepted. The latest is next year
  /// (model years run ahead of the calendar), so a typo such as 3000 is
  /// caught on the form instead of being stored and shown, or given to
  /// the AI assistant as a fact.
  static const int minYear = 1900;

  static int maxYear([DateTime? today]) => (today ?? DateTime.now()).year + 1;

  static VehicleFieldError? year(String? value, {DateTime? today}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return VehicleFieldError.yearRequired;
    if (!_year.hasMatch(text)) return VehicleFieldError.yearInvalid;
    final year = int.parse(text);
    if (year < minYear || year > maxYear(today)) {
      return VehicleFieldError.yearInvalid;
    }
    return null;
  }

  /// Optional; when given it must be a whole number that is not negative.
  static VehicleFieldError? odometer(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (!_integer.hasMatch(text)) return VehicleFieldError.odometerInvalid;
    if (text.startsWith('-') && int.parse(text) != 0) {
      return VehicleFieldError.odometerNegative;
    }
    return null;
  }

  /// Parses a valid odometer text; `null` when empty.
  static int? parseOdometer(String value) {
    final text = value.trim();
    return text.isEmpty ? null : int.parse(text).abs();
  }

  /// Builds the vehicle details from validated form values. Text is
  /// trimmed and empty optional values become `null`.
  static VehicleDetails buildDetails({
    required String make,
    required String model,
    required String year,
    required String licensePlate,
    required String odometer,
    FuelType? fuelType,
    DateTime? insuranceExpiry,
    DateTime? licenseExpiry,
  }) {
    final plate = licensePlate.trim();
    return VehicleDetails(
      make: make.trim(),
      model: model.trim(),
      year: int.parse(year.trim()),
      licensePlate: plate.isEmpty ? null : plate,
      odometerKm: parseOdometer(odometer),
      fuelType: fuelType,
      insuranceExpiry: _dateOnly(insuranceExpiry),
      licenseExpiry: _dateOnly(licenseExpiry),
    );
  }

  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);
}

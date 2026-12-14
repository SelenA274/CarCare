import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_validators.dart';

/// Localized text and formatting for vehicles (NFR-17).
extension VehicleMessages on AppLocalizations {
  String vehicleFieldErrorMessage(VehicleFieldError error) => switch (error) {
    VehicleFieldError.makeRequired => vehicleMakeRequired,
    VehicleFieldError.modelRequired => vehicleModelRequired,
    VehicleFieldError.yearRequired => vehicleYearRequired,
    VehicleFieldError.yearInvalid => vehicleYearInvalid,
    VehicleFieldError.odometerInvalid => vehicleOdometerInvalid,
    VehicleFieldError.odometerNegative => vehicleOdometerNegative,
  };

  String fuelTypeLabel(FuelType type) => switch (type) {
    FuelType.petrol => fuelTypePetrol,
    FuelType.diesel => fuelTypeDiesel,
    FuelType.hybrid => fuelTypeHybrid,
    FuelType.electric => fuelTypeElectric,
  };

  /// A calendar date in the interface language, e.g. "13 Dec 2026".
  String formatVehicleDate(DateTime date) =>
      DateFormat.yMMMd(localeName).format(date);

  /// Odometer with grouping and unit, e.g. "120,500 km".
  String formatOdometer(int km) =>
      vehicleOdometerValue(NumberFormat.decimalPattern(localeName).format(km));

  /// "Year · Plate", or just the year when there is no plate. The plate is
  /// isolated as left-to-right text, so it reads correctly in Hebrew.
  String vehicleSubtitle(Vehicle vehicle) {
    final plate = vehicle.details.licensePlate;
    return plate == null
        ? '${vehicle.details.year}'
        : '${vehicle.details.year} · ${ltrIsolate(plate)}';
  }
}

/// Wraps [text] in a left-to-right isolate (for plates and numbers inside
/// Hebrew text).
String ltrIsolate(String text) => '\u2066$text\u2069';

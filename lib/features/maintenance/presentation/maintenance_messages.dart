import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_validators.dart';

/// Localized text for the Maintenance Log (NFR-17).
extension MaintenanceMessages on AppLocalizations {
  String maintenanceTypeLabel(MaintenanceEventType type) => switch (type) {
    MaintenanceEventType.periodicService => maintenanceTypePeriodic,
    MaintenanceEventType.repair => maintenanceTypeRepair,
    MaintenanceEventType.inspection => maintenanceTypeInspection,
    MaintenanceEventType.partReplacement => maintenanceTypePartReplacement,
    MaintenanceEventType.custom => maintenanceTypeCustom,
  };

  String maintenanceSourceLabel(MaintenanceSource source) => switch (source) {
    MaintenanceSource.manual => maintenanceSourceManual,
    MaintenanceSource.invoice => maintenanceSourceInvoice,
  };

  /// The title of a record in lists: the type, or for a custom event its
  /// description when there is one.
  String maintenanceTitle(MaintenanceRecord record) {
    final description = record.details.description;
    if (record.type == MaintenanceEventType.custom &&
        description != null &&
        description.isNotEmpty) {
      return description.split('\n').first;
    }
    return maintenanceTypeLabel(record.type);
  }

  String maintenanceFieldErrorMessage(MaintenanceFieldError error) =>
      switch (error) {
        MaintenanceFieldError.typeRequired => maintenanceTypeRequired,
        MaintenanceFieldError.dateRequired => recordDateRequired,
        MaintenanceFieldError.dateInFuture => recordDateInFuture,
        MaintenanceFieldError.odometerInvalid => recordOdometerInvalid,
        MaintenanceFieldError.odometerTooLarge => recordOdometerTooLarge,
        MaintenanceFieldError.costInvalid => recordAmountInvalid,
        MaintenanceFieldError.costTooManyDecimals =>
          recordAmountTooManyDecimals,
        MaintenanceFieldError.costNegative => maintenanceCostNegative,
        MaintenanceFieldError.costTooLarge => recordAmountTooLarge,
        MaintenanceFieldError.dateInvalid => recordDateInvalid,
        MaintenanceFieldError.descriptionTooLong => recordTextTooLong(
          MaintenanceValidators.descriptionMaxLength,
        ),
      };
}

IconData maintenanceTypeIcon(MaintenanceEventType type) => switch (type) {
  MaintenanceEventType.periodicService => Icons.build_circle_outlined,
  MaintenanceEventType.repair => Icons.handyman_outlined,
  MaintenanceEventType.inspection => Icons.fact_check_outlined,
  MaintenanceEventType.partReplacement => Icons.settings_suggest_outlined,
  MaintenanceEventType.custom => Icons.edit_note_outlined,
};

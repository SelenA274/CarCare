import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/repair_shop.dart';

/// Texts of the Garage Finder. Names from the dataset stay in Hebrew in
/// both languages (GRF PRD §8.4).
extension GarageFinderMessages on AppLocalizations {
  String repairGroup(RepairGroup group) => switch (group) {
    RepairGroup.mechanics => finderGroupMechanics,
    RepairGroup.electrics => finderGroupElectrics,
    RepairGroup.bodyAndPaint => finderGroupBody,
    RepairGroup.tyres => finderGroupTyres,
    RepairGroup.suspensionAndBrakes => finderGroupSuspension,
    RepairGroup.airConditioning => finderGroupAirConditioning,
    RepairGroup.hybridAndElectric => finderGroupHybrid,
    RepairGroup.vehicleChecks => finderGroupChecks,
  };

  String shopKind(ShopKind kind) => switch (kind) {
    ShopKind.garage => finderKindGarage,
    ShopKind.testCentre => finderKindTestCentre,
  };

  /// Whole kilometres: the distance is an estimate to the town centre.
  String shopDistance(double metres) {
    final km = (metres / 1000).round();
    return km < 1 ? finderDistanceUnderOne : finderDistance(ltr('$km'));
  }
}

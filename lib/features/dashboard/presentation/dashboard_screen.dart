import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../expenses/presentation/vehicle_records_overview.dart';
import '../../find_my_car/application/parking_controller.dart';
import '../../find_my_car/presentation/parking_home_entry.dart';
import '../../reminders/presentation/dashboard_reminders_card.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/presentation/widgets/garage_status_views.dart';
import '../../vehicles/presentation/widgets/no_vehicle_card.dart';
import '../../vehicles/presentation/widgets/vehicle_switcher.dart';
import '../../../app/motion.dart';

/// SCR-02 – Home (GAR-FR-04): a short summary of the selected vehicle.
///
/// Refuel and/or charge in one tap (FUEL-FR-08), its reminders (REM-FR-09),
/// this month's expenses and its consumption. The full lists are in My car;
/// other records are added with the bottom bar's Add button. Without a
/// vehicle it shows "Add vehicle" (GAR-AC-01).
///
/// Find My Car: "Parked here" below the refuel / charge actions, or the
/// "Car parked" card, which stays also without an active vehicle (FMC
/// §6.4). Shown only when [parking] is given.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.onAddVehicle,
    required this.onOpenGarage,
    this.parking,
    this.onOpenParking,
  });

  final GarageController garage;
  final GarageServices services;
  final VoidCallback onAddVehicle;
  final VoidCallback onOpenGarage;

  /// The signed-in user's parking spot (Find My Car).
  final ParkingController? parking;

  /// Opens FMC-SCR-01.
  final OpenParkingDetails? onOpenParking;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: VehicleSwitcherAppBar(
      garage: garage,
      onAddVehicle: onAddVehicle,
      onOpenGarage: onOpenGarage,
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: garage,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            ContentWidth(
              child: ContentFade(
                phase: selectedVehiclePhase(garage),
                child: _content(),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _content() {
    if (garage.isLoading) return const GarageLoadingView();
    final failure = garage.failure;
    if (failure != null) {
      return GarageErrorView(failure: failure, onRetry: garage.retry);
    }
    final selected = garage.selectedVehicle;
    final parking = this.parking;
    if (selected == null) {
      final empty = NoVehicleCard(
        key: const Key('dashboard.emptyState'),
        hasArchived: garage.archivedVehicles.isNotEmpty,
        onAddVehicle: onAddVehicle,
        onOpenGarage: onOpenGarage,
      );
      if (parking == null) return empty;
      // A saved spot stays until "Found", also after the only vehicle was
      // archived or deleted (FMC §6.4).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ParkingHomeEntry(
            parking: parking,
            hasActiveVehicle: false,
            links: services.garageFinder.links,
            onOpenDetails: onOpenParking,
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          ),
          empty,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnergyActions(garage: garage, services: services, vehicle: selected),
        if (parking != null)
          ParkingHomeEntry(
            parking: parking,
            hasActiveVehicle: true,
            links: services.garageFinder.links,
            onOpenDetails: onOpenParking,
            padding: const EdgeInsets.only(top: AppSpacing.sm),
          ),
        DashboardRemindersCard(
          garage: garage,
          services: services,
          vehicle: selected,
        ),
        DashboardRecordsSection(
          garage: garage,
          services: services,
          vehicle: selected,
        ),
      ],
    );
  }
}

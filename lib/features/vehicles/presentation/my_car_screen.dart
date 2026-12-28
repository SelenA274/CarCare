import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../expenses/presentation/vehicle_records_overview.dart';
import '../application/garage_controller.dart';
import '../application/garage_services.dart';
import '../domain/vehicle.dart';
import 'vehicle_details_screen.dart';
import 'widgets/garage_status_views.dart';
import 'widgets/no_vehicle_card.dart';
import 'widgets/vehicle_image.dart';
import 'widgets/vehicle_switcher.dart';
import '../../../app/motion.dart';

/// My car: everything about the selected vehicle, one card per section –
/// details, maintenance, reminders, fuel and charging, expenses.
///
/// A new feature about the vehicle itself adds a card here
/// (docs/architecture/navigation.md).
class MyCarScreen extends StatelessWidget {
  const MyCarScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.onAddVehicle,
    required this.onOpenGarage,
  });

  final GarageController garage;
  final GarageServices services;
  final VoidCallback onAddVehicle;
  final VoidCallback onOpenGarage;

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
                child: _content(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    if (garage.isLoading) return const GarageLoadingView();
    final failure = garage.failure;
    if (failure != null) {
      return GarageErrorView(failure: failure, onRetry: garage.retry);
    }
    final vehicle = garage.selectedVehicle;
    if (vehicle == null) {
      return NoVehicleCard(
        key: const Key('myCar.emptyState'),
        hasArchived: garage.archivedVehicles.isNotEmpty,
        onAddVehicle: onAddVehicle,
        onOpenGarage: onOpenGarage,
      );
    }
    return _sections(context, vehicle);
  }

  Widget _sections(BuildContext context, Vehicle vehicle) {
    final l10n = AppLocalizations.of(context);
    final links = [
      VehicleRecordLink(
        id: 'details',
        icon: Icons.directions_car_outlined,
        label: l10n.vehicleDetailsSection,
        route: () => VehicleDetailsScreen.route(
          garage: garage,
          services: services,
          vehicleId: vehicle.id,
          showRecords: false,
        ),
      ),
      ...vehicleRecordLinks(
        l10n,
        garage: garage,
        services: services,
        vehicle: vehicle,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vehicle.imagePath != null) ...[
          VehicleImage(
            key: const Key('myCar.image'),
            loader: services.images,
            imagePath: vehicle.imagePath,
            semanticsLabel: l10n.vehicleImageSemantics(vehicle.displayName),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        for (final link in links)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: Key('myCar.${link.id}'),
                minTileHeight: 64,
                leading: Icon(
                  link.icon,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(link.label),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(link.route()),
              ),
            ),
          ),
      ],
    );
  }
}

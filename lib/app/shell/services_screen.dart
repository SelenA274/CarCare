import 'package:flutter/material.dart';

import '../../features/assistant/presentation/assistant_screen.dart';
import '../../features/garage_finder/presentation/garage_finder_screen.dart';
import '../../features/station_finder/presentation/station_finder_screen.dart';
import '../../features/vehicles/application/garage_controller.dart';
import '../../features/vehicles/application/garage_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/record_widgets.dart';
import '../theme_tokens.dart';
import 'unavailable_dialog.dart';

/// Services: a grid of tiles for features that find something or help the
/// driver. They do not need a vehicle (AI-FR-10).
///
/// A new service adds one tile to the list in [build]
/// (docs/architecture/navigation.md).
class ServicesScreen extends StatelessWidget {
  const ServicesScreen({
    super.key,
    required this.garage,
    required this.services,
  });

  final GarageController garage;
  final GarageServices services;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tiles = [
      _ServiceTile(
        key: const Key('services.assistant'),
        icon: Icons.auto_awesome_outlined,
        label: l10n.assistantTitle,
        onTap: () => services.assistant == null
            ? showUnavailableDialog(context, title: l10n.assistantTitle)
            : Navigator.of(
                context,
              ).push(AssistantScreen.route(garage: garage, services: services)),
      ),
      _ServiceTile(
        key: const Key('services.garageFinder'),
        icon: Icons.car_repair_outlined,
        label: l10n.finderTitle,
        onTap: () =>
            Navigator.of(context)
                .push(GarageFinderScreen.route(services.garageFinder)),
      ),
      _ServiceTile(
        key: const Key('services.stationFinder'),
        icon: Icons.local_gas_station_outlined,
        label: l10n.stationTitle,
        onTap: () => Navigator.of(context).push(
          StationFinderScreen.route(
            services.stationFinder,
            vehicle: garage.selectedVehicle?.details.vehicleType,
          ),
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.page,
        title: Semantics(header: true, child: Text(l10n.navServices)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            ContentWidth(
              child: LayoutBuilder(
                builder: (context, constraints) => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      for (final tile in tiles)
                        SizedBox(
                          width: (constraints.maxWidth - AppSpacing.md) / 2,
                          child: tile,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 132),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 36, color: theme.colorScheme.primary),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

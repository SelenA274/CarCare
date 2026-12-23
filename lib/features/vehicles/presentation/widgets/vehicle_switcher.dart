import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/brand/car_care_logo.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../application/garage_controller.dart';
import '../vehicle_messages.dart';

/// App bar of Home and My car: the selected vehicle's name, which opens the
/// list to change vehicle, add one or open My Garage (GAR-FR-04). Without a
/// vehicle it shows the app name.
class VehicleSwitcherAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const VehicleSwitcherAppBar({
    super.key,
    required this.garage,
    required this.onAddVehicle,
    required this.onOpenGarage,
  });

  final GarageController garage;
  final VoidCallback onAddVehicle;
  final VoidCallback onOpenGarage;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    titleSpacing: AppSpacing.md,
    title: ListenableBuilder(
      listenable: garage,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        final vehicle = garage.failure == null ? garage.selectedVehicle : null;
        final row = Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: CarSymbol(
                  height: 20,
                  bodyColor: AppColorTokens.of(context).logoForeground,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Text(
                  vehicle?.displayName ?? l10n.appTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (vehicle != null) const Icon(Icons.expand_more),
            ],
          ),
        );
        if (vehicle == null) return Semantics(header: true, child: row);
        return Semantics(
          button: true,
          label: l10n.vehicleSwitcherLabel(vehicle.displayName),
          excludeSemantics: true,
          onTap: () => _open(context),
          child: InkWell(
            key: const Key('vehicleSwitcher.open'),
            borderRadius: BorderRadius.circular(AppRadii.button),
            onTap: () => _open(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.minTouchTarget,
              ),
              child: row,
            ),
          ),
        );
      },
    ),
  );

  Future<void> _open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) {
      void close(VoidCallback action) {
        Navigator.of(sheet).pop();
        action();
      }

      return ListenableBuilder(
        listenable: garage,
        builder: (context, _) {
          final l10n = AppLocalizations.of(context);
          final theme = Theme.of(context);
          final selectedId = garage.selectedVehicle?.id;
          return SingleChildScrollView(
            key: const Key('vehicleSwitcher.sheet'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.vehicleSwitcherTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final v in garage.activeVehicles)
                  ListTile(
                    key: Key('vehicleSwitcher.vehicle.${v.id}'),
                    contentPadding: EdgeInsets.zero,
                    selected: v.id == selectedId,
                    leading: const Icon(Icons.directions_car_outlined),
                    title: Text(v.displayName),
                    subtitle: Text(l10n.vehicleSubtitle(v)),
                    trailing: v.id == selectedId
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => close(() => garage.select(v.id)),
                  ),
                const SizedBox(height: AppSpacing.lg),
                AppSecondaryButton(
                  key: const Key('vehicleSwitcher.add'),
                  label: l10n.dashboardAddVehicle,
                  icon: Icons.add,
                  onPressed: () => close(onAddVehicle),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('vehicleSwitcher.garage'),
                  label: l10n.dashboardMyVehicles,
                  icon: Icons.garage_outlined,
                  onPressed: () => close(onOpenGarage),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

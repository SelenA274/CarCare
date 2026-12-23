import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../expenses/presentation/vehicle_records_overview.dart';
import '../application/garage_controller.dart';
import '../application/garage_services.dart';
import '../application/vehicle_actions_controller.dart';
import '../domain/vehicle.dart';
import 'vehicle_form_screen.dart';
import 'vehicle_messages.dart';
import 'widgets/vehicle_action_flows.dart';
import 'widgets/vehicle_image.dart';
import 'widgets/vehicle_menu_button.dart';
import '../../../shared/widgets/result_snack_bar.dart';

/// SCR-05 – Vehicle details (GAR-FR-05): details, photo and important dates,
/// with edit, archive and delete.
///
/// Archived vehicles are read-only: only permanent deletion is offered.
///
/// Links to the vehicle's maintenance history, fuel log and expenses
/// (GAR-AC-04) are in the "Records and costs" section.
class VehicleDetailsScreen extends StatefulWidget {
  const VehicleDetailsScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
    this.showRecords = true,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;

  /// Off when opened from My car, which already shows these links. An
  /// archived vehicle is not in My car, so it always has them.
  final bool showRecords;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
    bool showRecords = true,
  }) => MaterialPageRoute<void>(
    builder: (_) => VehicleDetailsScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
      showRecords: showRecords,
    ),
  );

  @override
  State<VehicleDetailsScreen> createState() => _VehicleDetailsScreenState();
}

class _VehicleDetailsScreenState extends State<VehicleDetailsScreen> {
  late final VehicleActionsController _actions = VehicleActionsController(
    repository: widget.services.repository,
    ownerId: widget.garage.ownerId,
  );

  @override
  void dispose() {
    _actions.dispose();
    super.dispose();
  }

  Future<void> _edit(Vehicle vehicle) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final savedId = await Navigator.of(context).push(
      VehicleFormScreen.route(
        services: widget.services,
        ownerId: widget.garage.ownerId,
        vehicle: vehicle,
      ),
    );
    if (savedId != null) {
      showResultSnackBar(
        messenger,
        key: const Key('vehicle.saved'),
        message: l10n.vehicleSaved,
      );
    }
  }

  Future<void> _delete(Vehicle vehicle) async {
    final deleted = await confirmAndDelete(context, _actions, vehicle);
    if (deleted && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, _actions]),
      builder: (context, _) {
        final vehicle = widget.garage.vehicleById(widget.vehicleId);
        return Scaffold(
          appBar: AppBar(
            title: Semantics(
              header: true,
              child: Text(
                vehicle?.displayName ?? '',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            actions: [
              if (vehicle != null)
                VehicleMenuButton(
                  key: const Key('vehicleDetails.menu'),
                  vehicle: vehicle,
                  enabled: !_actions.isBusy,
                  onEdit: () => _edit(vehicle),
                  onArchive: () =>
                      confirmAndArchive(context, _actions, vehicle),
                  onDelete: () => _delete(vehicle),
                ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: SafeArea(
            child: vehicle == null
                ? _Unavailable(message: l10n.vehicleUnavailable)
                : _body(context, l10n, vehicle),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, Vehicle vehicle) {
    final d = vehicle.details;
    String orNotSet(String? value) => value ?? l10n.vehicleNotSpecified;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (vehicle.isArchived) ...[
                  MessageBanner.info(
                    key: const Key('vehicleDetails.archivedNotice'),
                    message: l10n.vehicleArchivedNotice,
                    icon: Icons.inventory_2_outlined,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (vehicle.imagePath != null) ...[
                  VehicleImage(
                    key: const Key('vehicleDetails.image'),
                    loader: widget.services.images,
                    imagePath: vehicle.imagePath,
                    semanticsLabel: l10n.vehicleImageSemantics(
                      vehicle.displayName,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                _Section(
                  title: l10n.vehicleDetailsSection,
                  rows: [
                    _InfoRow(l10n.vehicleMakeLabel, d.make),
                    _InfoRow(l10n.vehicleModelLabel, d.model),
                    _InfoRow(l10n.vehicleYearLabel, '${d.year}', ltr: true),
                    _InfoRow(
                      l10n.vehicleTypeLabel,
                      l10n.vehicleTypeName(d.vehicleType),
                      key: const Key('vehicleDetails.type'),
                    ),
                    if (d.powertrain != null)
                      _InfoRow(
                        l10n.vehiclePowertrainLabel,
                        l10n.powertrainName(d.powertrain!),
                        key: const Key('vehicleDetails.powertrain'),
                      ),
                    if (d.vehicleType.hasBatteryCapacity)
                      _InfoRow(
                        l10n.vehicleBatteryLabel,
                        d.batteryCapacityKwh == null
                            ? l10n.vehicleNotSpecified
                            : l10n.formatBatteryCapacity(d.batteryCapacityKwh!),
                        key: const Key('vehicleDetails.battery'),
                      ),
                    _InfoRow(
                      l10n.vehicleLicensePlateLabel,
                      orNotSet(d.licensePlate),
                      ltr: d.licensePlate != null,
                    ),
                    _InfoRow(
                      l10n.vehicleOdometerLabel,
                      d.odometerKm == null
                          ? l10n.vehicleNotSpecified
                          : l10n.formatOdometer(d.odometerKm!),
                      key: const Key('vehicleDetails.odometer'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _Section(
                  title: l10n.vehicleDatesSection,
                  rows: [
                    _InfoRow(
                      l10n.vehicleInsuranceExpiryLabel,
                      d.insuranceExpiry == null
                          ? l10n.vehicleNotSpecified
                          : l10n.formatVehicleDate(d.insuranceExpiry!),
                    ),
                    _InfoRow(
                      l10n.vehicleLicenseExpiryLabel,
                      d.licenseExpiry == null
                          ? l10n.vehicleNotSpecified
                          : l10n.formatVehicleDate(d.licenseExpiry!),
                    ),
                  ],
                ),
                if (vehicle.isActive) ...[
                  const SizedBox(height: AppSpacing.xl),
                  AppSecondaryButton(
                    key: const Key('vehicleDetails.updateOdometer'),
                    label: l10n.vehicleActionUpdateOdometer,
                    icon: Icons.speed,
                    onPressed: _actions.isBusy
                        ? null
                        : () => showOdometerDialog(context, _actions, vehicle),
                  ),
                ],
                if (widget.showRecords || vehicle.isArchived) ...[
                  const SizedBox(height: AppSpacing.lg),
                  VehicleRecordsLinks(
                    garage: widget.garage,
                    services: widget.services,
                    vehicle: vehicle,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<_InfoRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: AppSpacing.lg),
            row,
          ],
        ],
      ),
    );
  }
}

/// A label and value, read as one item by screen readers.
class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {super.key, this.ltr = false});

  final String label;
  final String value;

  /// Numbers and plates are always shown left-to-right.
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xs,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            ltr ? ltrIsolate(value) : value,
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Text(
        message,
        key: const Key('vehicleDetails.unavailable'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}

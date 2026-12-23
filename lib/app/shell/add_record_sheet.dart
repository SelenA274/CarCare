import 'package:flutter/material.dart';

import '../../features/expenses/presentation/expense_form_screen.dart';
import '../../features/invoices/presentation/invoice_scan_screen.dart';
import '../../features/maintenance/presentation/maintenance_flows.dart';
import '../../features/vehicles/application/garage_controller.dart';
import '../../features/vehicles/application/garage_services.dart';
import '../../features/vehicles/domain/vehicle.dart';
import '../../features/vehicles/presentation/widgets/garage_status_views.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/app_buttons.dart';
import '../theme_tokens.dart';
import 'unavailable_dialog.dart';

/// The Add button's list: records for the selected vehicle, named at the
/// top. Refuelling and charging are on Home only, so nothing appears twice.
///
/// At most six entries; a new recording feature adds its entry here
/// (docs/architecture/navigation.md).
Future<void> showAddRecordSheet(
  BuildContext context, {
  required GarageController garage,
  required GarageServices services,
  required VoidCallback onAddVehicle,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheet) {
    // Closes the sheet, then opens the form above the page.
    void open(VoidCallback action) {
      Navigator.of(sheet).pop();
      action();
    }

    return ListenableBuilder(
      listenable: garage,
      builder: (_, _) => SingleChildScrollView(
        key: const Key('add.sheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: _content(
          sheet,
          garage: garage,
          onAddVehicle: () => open(onAddVehicle),
          onMaintenance: (vehicle) => open(
            () => openMaintenanceForm(
              context,
              services: services,
              ownerId: garage.ownerId,
              vehicle: vehicle,
            ),
          ),
          onExpense: (vehicle) => open(
            () => openExpenseForm(
              context,
              garage: garage,
              services: services,
              vehicleId: vehicle.id,
            ),
          ),
          onScan: (vehicle) => open(
            () => services.invoiceScanning == null
                ? showUnavailableDialog(
                    context,
                    title: AppLocalizations.of(context).dashboardScanInvoice,
                  )
                : openInvoiceScan(
                    context,
                    garage: garage,
                    services: services,
                    vehicle: vehicle,
                  ),
          ),
        ),
      ),
    );
  },
);

Widget _content(
  BuildContext context, {
  required GarageController garage,
  required VoidCallback onAddVehicle,
  required ValueChanged<Vehicle> onMaintenance,
  required ValueChanged<Vehicle> onExpense,
  required ValueChanged<Vehicle> onScan,
}) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  if (garage.isLoading) return const GarageLoadingView();
  final failure = garage.failure;
  if (failure != null) {
    return GarageErrorView(failure: failure, onRetry: garage.retry);
  }

  Widget title(String text) => Semantics(
    header: true,
    child: Text(text, style: theme.textTheme.titleLarge),
  );

  final vehicle = garage.selectedVehicle;
  if (vehicle == null) {
    return Column(
      key: const Key('add.noVehicle'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(l10n.navAdd),
        const SizedBox(height: AppSpacing.sm),
        Text(l10n.addRecordNoVehicle, style: theme.textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.xl),
        AppPrimaryButton(
          key: const Key('add.vehicle'),
          label: l10n.dashboardAddVehicle,
          icon: Icons.add,
          onPressed: onAddVehicle,
        ),
      ],
    );
  }

  Widget entry(
    String id,
    IconData icon,
    String label,
    ValueChanged<Vehicle> onTap,
  ) => ListTile(
    key: Key('add.$id'),
    minTileHeight: 56,
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: theme.colorScheme.primary),
    title: Text(label),
    onTap: () => onTap(vehicle),
  );

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title(l10n.addRecordFor(vehicle.displayName)),
      const SizedBox(height: AppSpacing.sm),
      entry(
        'maintenance',
        Icons.build_circle_outlined,
        l10n.dashboardAddMaintenance,
        onMaintenance,
      ),
      entry('expense', Icons.receipt_long_outlined, l10n.expenseAdd, onExpense),
      entry(
        'scanInvoice',
        Icons.document_scanner_outlined,
        l10n.dashboardScanInvoice,
        onScan,
      ),
    ],
  );
}

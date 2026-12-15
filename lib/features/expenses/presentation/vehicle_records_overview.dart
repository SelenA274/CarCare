import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../fuel/presentation/fuel_log_screen.dart';
import '../../invoices/presentation/invoice_scan_screen.dart';
import '../../maintenance/presentation/maintenance_flows.dart';
import '../../maintenance/presentation/maintenance_history_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/vehicle_records_controller.dart';
import 'expense_form_screen.dart';
import 'expenses_screen.dart';

/// Dashboard (SCR-02) sections for the selected vehicle: quick actions
/// (refuel, expense, maintenance – one tap each, FUEL-FR-08, EXP-FR-08,
/// MNT-NFR-06), this month's expenses (EXP-FR-09) and the latest fuel
/// consumption, with links to the full screens.
class DashboardRecordsSection extends StatefulWidget {
  const DashboardRecordsSection({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicle,
    this.now,
  });

  final GarageController garage;
  final GarageServices services;
  final Vehicle vehicle;
  final DateTime? now;

  @override
  State<DashboardRecordsSection> createState() =>
      _DashboardRecordsSectionState();
}

class _DashboardRecordsSectionState extends State<DashboardRecordsSection> {
  late VehicleRecordsController _records = _create();

  VehicleRecordsController _create() => VehicleRecordsController(
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.vehicle.id,
  );

  @override
  void didUpdateWidget(DashboardRecordsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicle.id != widget.vehicle.id) {
      _records.dispose();
      _records = _create();
    }
  }

  @override
  void dispose() {
    _records.dispose();
    super.dispose();
  }

  void _push(Route<void> route) => Navigator.of(context).push(route);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = widget.vehicle;
    final ownerId = widget.garage.ownerId;
    final today = CalendarDate.today(widget.now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Semantics(
          header: true,
          child: Text(
            l10n.dashboardQuickActions,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                key: const Key('dashboard.addFuel'),
                icon: Icons.local_gas_station_outlined,
                label: l10n.fuelAdd,
                onTap: () => openFuelForm(
                  context,
                  services: widget.services,
                  ownerId: ownerId,
                  vehicle: v,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _QuickAction(
                key: const Key('dashboard.addExpense'),
                icon: Icons.receipt_long_outlined,
                label: l10n.expenseAdd,
                onTap: () => openExpenseForm(
                  context,
                  garage: widget.garage,
                  services: widget.services,
                  vehicleId: v.id,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _QuickAction(
                key: const Key('dashboard.addMaintenance'),
                icon: Icons.build_circle_outlined,
                label: l10n.dashboardAddMaintenance,
                onTap: () => openMaintenanceForm(
                  context,
                  services: widget.services,
                  ownerId: ownerId,
                  vehicle: v,
                ),
              ),
            ),
          ],
        ),
        // Invoice scanning (INV-FR-11), when this build has an AI service.
        if (widget.services.invoiceScanning != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('dashboard.scanInvoice'),
            label: l10n.dashboardScanInvoice,
            icon: Icons.document_scanner_outlined,
            onPressed: () => openInvoiceScan(
              context,
              garage: widget.garage,
              services: widget.services,
              vehicle: v,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        ListenableBuilder(
          listenable: _records,
          builder: (context, _) {
            if (_records.isLoading) return const RecordsLoadingView();
            if (_records.failure != null) {
              return RecordsErrorView(
                failure: _records.failure!,
                onRetry: _records.retry,
              );
            }
            final summary = _records.ledger.month(today.year, today.month);
            final latest = _records.consumption.latest;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MonthSummaryCard(
                  key: const Key('dashboard.monthExpenses'),
                  summary: summary,
                  compact: true,
                  title: l10n.dashboardMonthExpenses(
                    l10n.formatMonth(today.year, today.month),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('dashboard.viewExpenses'),
                  label: l10n.dashboardViewExpenses,
                  icon: Icons.bar_chart,
                  onPressed: () => _push(
                    ExpensesScreen.route(
                      garage: widget.garage,
                      services: widget.services,
                      initialVehicleId: v.id,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  key: const Key('dashboard.fuel'),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.speed,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                l10n.fuelConsumptionTitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          latest == null
                              ? l10n.fuelNotEnoughData
                              : ltr(l10n.formatKmPerLiter(latest.kmPerLiter)),
                          key: const Key('dashboard.fuelValue'),
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('dashboard.openFuelLog'),
                  label: l10n.fuelLogTitle,
                  icon: Icons.local_gas_station_outlined,
                  onPressed: () => _push(
                    FuelLogScreen.route(
                      garage: widget.garage,
                      services: widget.services,
                      vehicleId: v.id,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('dashboard.openMaintenance'),
                  label: l10n.maintenanceHistoryTitle,
                  icon: Icons.history,
                  onPressed: () => _push(
                    MaintenanceHistoryScreen.route(
                      garage: widget.garage,
                      services: widget.services,
                      vehicleId: v.id,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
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
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: scheme.onPrimaryContainer, size: 28),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Links from the vehicle details screen (SCR-05, GAR-AC-04) to the
/// vehicle's maintenance history, fuel log and expenses, and to its
/// reminders while it is active (SCR-09; D11).
class VehicleRecordsLinks extends StatelessWidget {
  const VehicleRecordsLinks({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicle,
  });

  final GarageController garage;
  final GarageServices services;
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void push(Route<void> r) => Navigator.of(context).push(r);
    Widget tile(Key key, IconData icon, String label, VoidCallback onTap) =>
        ListTile(
          key: key,
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );
    return SectionCard(
      key: const Key('vehicleDetails.records'),
      title: l10n.vehicleRecordsSection,
      child: Column(
        children: [
          tile(
            const Key('vehicleDetails.maintenance'),
            Icons.build_circle_outlined,
            l10n.maintenanceHistoryTitle,
            () => push(
              MaintenanceHistoryScreen.route(
                garage: garage,
                services: services,
                vehicleId: vehicle.id,
              ),
            ),
          ),
          if (vehicle.isActive)
            tile(
              const Key('vehicleDetails.reminders'),
              Icons.notifications_outlined,
              l10n.remindersTitle,
              () => push(
                RemindersScreen.route(
                  garage: garage,
                  services: services,
                  vehicleId: vehicle.id,
                ),
              ),
            ),
          tile(
            const Key('vehicleDetails.fuel'),
            Icons.local_gas_station_outlined,
            l10n.fuelLogTitle,
            () => push(
              FuelLogScreen.route(
                garage: garage,
                services: services,
                vehicleId: vehicle.id,
              ),
            ),
          ),
          tile(
            const Key('vehicleDetails.expenses'),
            Icons.receipt_long_outlined,
            l10n.expensesTitle,
            () => push(
              ExpensesScreen.route(
                garage: garage,
                services: services,
                initialVehicleId: vehicle.id,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

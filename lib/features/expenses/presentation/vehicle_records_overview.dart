import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../fuel/presentation/energy_form_parts.dart';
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
/// (refuel and/or charge, expense, maintenance – one tap each, FUEL-FR-08,
/// EXP-FR-08, MNT-NFR-06), this month's expenses (EXP-FR-09) and the latest
/// consumption or energy cost, with links to the full screens. The vehicle
/// type decides which of them are shown (GAR-FR-13, FUEL-FR-11).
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

  /// km/L, kWh/100 km or the estimated ₪/100 km, by vehicle type
  /// (FR-018, FR-040, FR-041), or why there is no value yet.
  Widget _energyCard(AppLocalizations l10n, Vehicle vehicle) {
    final type = vehicle.details.vehicleType;
    if (type.showsEnergyCost) {
      final cost = _records.energyCost;
      return _EnergyCard(
        key: const Key('dashboard.energyCost'),
        title: '${l10n.energyCostTitle} · ${l10n.energyCostEstimate}',
        valueKey: const Key('dashboard.energyCostValue'),
        value: cost == null
            ? l10n.fuelNotEnoughData
            : l10n.formatCostPer100Km(cost.agorotPer100Km),
      );
    }
    if (type.showsElectricConsumption) {
      final capacity = vehicle.details.batteryCapacityKwh;
      final latest = _records.electricConsumption(capacity).latest;
      return _EnergyCard(
        key: const Key('dashboard.electric'),
        title: l10n.electricConsumptionTitle,
        valueKey: const Key('dashboard.electricValue'),
        value: latest != null
            ? isolated(l10n.formatKwhPer100Km(latest.kwhPer100Km))
            : capacity == null
            ? l10n.electricNoCapacityTitle
            : l10n.fuelNotEnoughData,
      );
    }
    final latest = _records.consumption.latest;
    return _EnergyCard(
      key: const Key('dashboard.fuel'),
      title: l10n.fuelConsumptionTitle,
      valueKey: const Key('dashboard.fuelValue'),
      value: latest == null
          ? l10n.fuelNotEnoughData
          : isolated(l10n.formatKmPerLiter(latest.kmPerLiter)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = widget.vehicle;
    final type = v.details.vehicleType;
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
        _QuickActions(
          actions: [
            if (type.canRefuel)
              _QuickAction(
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
            if (type.canCharge)
              _QuickAction(
                key: const Key('dashboard.addCharging'),
                icon: Icons.ev_station_outlined,
                label: l10n.chargingAdd,
                onTap: () => openChargingForm(
                  context,
                  services: widget.services,
                  ownerId: ownerId,
                  vehicle: v,
                ),
              ),
            _QuickAction(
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
            _QuickAction(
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
                _energyCard(l10n, v),
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('dashboard.openFuelLog'),
                  label: energyLogTitle(l10n, type),
                  icon: energyLogIcon(type),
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

/// The quick actions in one row, or in two rows of two when a plug-in
/// hybrid has four, so the labels stay readable on small screens.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final perRow = actions.length > 3 ? 2 : actions.length;
    return Column(
      children: [
        for (var start = 0; start < actions.length; start += perRow) ...[
          if (start > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = start; i < start + perRow; i++) ...[
                if (i > start) const SizedBox(width: AppSpacing.sm),
                Expanded(child: actions[i]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// The latest consumption or energy cost, read as one item by screen
/// readers.
class _EnergyCard extends StatelessWidget {
  const _EnergyCard({
    super.key,
    required this.title,
    required this.value,
    required this.valueKey,
  });

  final String title;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.speed, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(value, key: valueKey, style: theme.textTheme.titleLarge),
          ],
        ),
      ),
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
            energyLogIcon(vehicle.details.vehicleType),
            energyLogTitle(l10n, vehicle.details.vehicleType),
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

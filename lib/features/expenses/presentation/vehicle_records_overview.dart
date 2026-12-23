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
import '../../maintenance/presentation/maintenance_history_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/vehicle_records_controller.dart';
import 'expenses_screen.dart';
import '../../../app/motion.dart';
import '../../../shared/widgets/animated_amount.dart';

/// Home (SCR-02): refuel and/or charge in one tap (FUEL-FR-08). The vehicle
/// type decides which of them are shown (GAR-FR-13, FUEL-FR-11).
class EnergyActions extends StatelessWidget {
  const EnergyActions({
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
    final type = vehicle.details.vehicleType;
    return Column(
      children: [
        if (type.canRefuel)
          AppPrimaryButton(
            key: const Key('dashboard.addFuel'),
            icon: Icons.local_gas_station_outlined,
            label: l10n.dashboardRefuelled,
            onPressed: () => openFuelForm(
              context,
              services: services,
              ownerId: garage.ownerId,
              vehicle: vehicle,
            ),
          ),
        if (type.canRefuel && type.canCharge)
          const SizedBox(height: AppSpacing.sm),
        if (type.canCharge)
          AppPrimaryButton(
            key: const Key('dashboard.addCharging'),
            icon: Icons.ev_station_outlined,
            label: l10n.dashboardCharged,
            onPressed: () => openChargingForm(
              context,
              services: services,
              ownerId: garage.ownerId,
              vehicle: vehicle,
            ),
          ),
      ],
    );
  }
}

/// Home (SCR-02) summary of the selected vehicle: this month's expenses
/// (EXP-FR-09) and the latest consumption or energy cost. The full screens
/// are in My car.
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
        value: cost?.agorotPer100Km.toDouble(),
        format: (value) => l10n.formatCostPer100Km(value.round()),
        noValue: l10n.fuelNotEnoughData,
      );
    }
    if (type.showsElectricConsumption) {
      final capacity = vehicle.details.batteryCapacityKwh;
      final latest = _records.electricConsumption(capacity).latest;
      return _EnergyCard(
        key: const Key('dashboard.electric'),
        title: l10n.electricConsumptionTitle,
        valueKey: const Key('dashboard.electricValue'),
        value: latest?.kwhPer100Km,
        format: (value) => isolated(l10n.formatKwhPer100Km(value)),
        noValue: capacity == null
            ? l10n.electricNoCapacityTitle
            : l10n.fuelNotEnoughData,
      );
    }
    final latest = _records.consumption.latest;
    return _EnergyCard(
      key: const Key('dashboard.fuel'),
      title: l10n.fuelConsumptionTitle,
      valueKey: const Key('dashboard.fuelValue'),
      value: latest?.kmPerLiter,
      format: (value) => isolated(l10n.formatKmPerLiter(value)),
      noValue: l10n.fuelNotEnoughData,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = CalendarDate.today(widget.now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        ListenableBuilder(
          listenable: _records,
          builder: (context, _) {
            if (_records.isLoading) {
              return const ContentFade(
                phase: ContentPhase.loading,
                child: RecordsLoadingView(items: 2),
              );
            }
            if (_records.failure != null) {
              return ContentFade(
                phase: ContentPhase.error,
                child: RecordsErrorView(
                  failure: _records.failure!,
                  onRetry: _records.retry,
                ),
              );
            }
            final summary = _records.ledger.month(today.year, today.month);
            return ContentFade(
              phase: ContentPhase.content,
              child: Column(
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
                  const SizedBox(height: AppSpacing.lg),
                  _energyCard(l10n, widget.vehicle),
                ],
              ),
            );
          },
        ),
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
    required this.format,
    required this.noValue,
    required this.valueKey,
  });

  final String title;

  /// `null` shows [noValue], which says why there is no value.
  final double? value;
  final String Function(double value) format;
  final String noValue;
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
            if (value case final value?)
              AnimatedAmount(
                value: value,
                format: format,
                textKey: valueKey,
                style: theme.textTheme.titleLarge,
              )
            else
              Text(noValue, key: valueKey, style: theme.textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

/// A link to one of a vehicle's record screens.
class VehicleRecordLink {
  const VehicleRecordLink({
    required this.id,
    required this.icon,
    required this.label,
    required this.route,
  });

  final String id;
  final IconData icon;
  final String label;
  final Route<void> Function() route;
}

/// The record screens of [vehicle] (GAR-AC-04), used by My car and by the
/// vehicle details screen: maintenance history, reminders while it is
/// active (SCR-09; D11), fuel and charging log, expenses.
List<VehicleRecordLink> vehicleRecordLinks(
  AppLocalizations l10n, {
  required GarageController garage,
  required GarageServices services,
  required Vehicle vehicle,
}) => [
  VehicleRecordLink(
    id: 'maintenance',
    icon: Icons.build_circle_outlined,
    label: l10n.maintenanceHistoryTitle,
    route: () => MaintenanceHistoryScreen.route(
      garage: garage,
      services: services,
      vehicleId: vehicle.id,
    ),
  ),
  if (vehicle.isActive)
    VehicleRecordLink(
      id: 'reminders',
      icon: Icons.notifications_outlined,
      label: l10n.remindersTitle,
      route: () => RemindersScreen.route(
        garage: garage,
        services: services,
        vehicleId: vehicle.id,
      ),
    ),
  VehicleRecordLink(
    id: 'fuel',
    icon: energyLogIcon(vehicle.details.vehicleType),
    label: energyLogTitle(l10n, vehicle.details.vehicleType),
    route: () => FuelLogScreen.route(
      garage: garage,
      services: services,
      vehicleId: vehicle.id,
    ),
  ),
  VehicleRecordLink(
    id: 'expenses',
    icon: Icons.receipt_long_outlined,
    label: l10n.expensesTitle,
    route: () => ExpensesScreen.route(
      garage: garage,
      services: services,
      initialVehicleId: vehicle.id,
    ),
  ),
];

/// The record links on the vehicle details screen (SCR-05, GAR-AC-04).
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
    return SectionCard(
      key: const Key('vehicleDetails.records'),
      title: l10n.vehicleRecordsSection,
      child: Column(
        children: [
          for (final link in vehicleRecordLinks(
            l10n,
            garage: garage,
            services: services,
            vehicle: vehicle,
          ))
            ListTile(
              key: Key('vehicleDetails.${link.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                link.icon,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(link.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(link.route()),
            ),
        ],
      ),
    );
  }
}

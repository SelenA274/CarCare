import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../expenses/application/vehicle_records_controller.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_form_screen.dart';
import '../domain/charging_record.dart';
import '../domain/electric_consumption.dart';
import '../domain/energy_cost.dart';
import '../domain/fuel_consumption.dart';
import '../domain/fuel_record.dart';
import 'charging_form_screen.dart';
import 'charging_section.dart';
import 'consumption_trend.dart';
import 'energy_form_parts.dart';
import 'fuel_form_screen.dart';
import 'fuel_section.dart';
import '../../../app/motion.dart';

/// Opens the refuelling form for [vehicle] (add, or edit [record]) and
/// shows the result once the server confirmed it.
Future<void> openFuelForm(
  BuildContext context, {
  required GarageServices services,
  required String ownerId,
  required Vehicle vehicle,
  FuelRecord? record,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await Navigator.of(context).push(
    FuelFormScreen.route(
      services: services,
      ownerId: ownerId,
      vehicle: vehicle,
      record: record,
    ),
  );
  if (saved == true) {
    showResultSnackBar(
      messenger,
      key: const Key('fuel.saved'),
      message: l10n.fuelSaved,
    );
  }
}

/// Opens the charging form for [vehicle] (add, or edit [record]) and shows
/// the result once the server confirmed it.
Future<void> openChargingForm(
  BuildContext context, {
  required GarageServices services,
  required String ownerId,
  required Vehicle vehicle,
  ChargingRecord? record,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await Navigator.of(context).push(
    ChargingFormScreen.route(
      services: services,
      ownerId: ownerId,
      vehicle: vehicle,
      record: record,
    ),
  );
  if (saved == true) {
    showResultSnackBar(
      messenger,
      key: const Key('charging.saved'),
      message: l10n.chargingSaved,
    );
  }
}

/// SCR-08 – Fuel & Charging Log of one vehicle: consumption or energy cost,
/// trend, history and add (FUEL-FR-01 … 07, 11 … 19).
///
/// The vehicle type decides what is shown (GAR-FR-13, FUEL-FR-11):
/// * petrol, diesel, hybrid: fuel consumption, trend and refuels;
/// * electric: electricity consumption, trend and charges;
/// * plug-in hybrid: the estimated cost per 100 km, with one tab for
///   refuels and one for charges.
///
/// Records of the other kind, kept from before the type was changed, are
/// listed below and stay editable, but no new ones can be added
/// (GAR-AC-15).
class FuelLogScreen extends StatefulWidget {
  const FuelLogScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
    this.showCharging = false,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;

  /// Opens a plug-in hybrid's log on the charging tab.
  final bool showCharging;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
    bool showCharging = false,
  }) => MaterialPageRoute<void>(
    builder: (_) => FuelLogScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
      showCharging: showCharging,
    ),
  );

  @override
  State<FuelLogScreen> createState() => _FuelLogScreenState();
}

class _FuelLogScreenState extends State<FuelLogScreen>
    with SingleTickerProviderStateMixin {
  late final VehicleRecordsController _records = VehicleRecordsController(
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.vehicleId,
    kinds: const {VehicleRecordKind.fuel, VehicleRecordKind.charging},
  );
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.showCharging ? 1 : 0,
  );

  @override
  void dispose() {
    _tabs.dispose();
    _records.dispose();
    super.dispose();
  }

  void _openRefuel(Vehicle vehicle, [FuelRecord? record]) => openFuelForm(
    context,
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicle: vehicle,
    record: record,
  );

  void _openCharge(Vehicle vehicle, [ChargingRecord? record]) =>
      openChargingForm(
        context,
        services: widget.services,
        ownerId: widget.garage.ownerId,
        vehicle: vehicle,
        record: record,
      );

  /// Whether charging is what the screen shows now: the only kind of an
  /// electric vehicle, or the selected tab of a plug-in hybrid.
  bool _isOnCharging(VehicleType type) =>
      type.canCharge && (!type.canRefuel || _tabs.index == 1);

  Widget _addButton(AppLocalizations l10n, Vehicle vehicle) =>
      _isOnCharging(vehicle.details.vehicleType)
      ? FloatingActionButton.extended(
          key: const Key('charging.add'),
          onPressed: () => _openCharge(vehicle),
          icon: const Icon(Icons.bolt_outlined),
          label: Text(l10n.chargingAdd),
        )
      : FloatingActionButton.extended(
          key: const Key('fuel.add'),
          onPressed: () => _openRefuel(vehicle),
          icon: const Icon(Icons.local_gas_station_outlined),
          label: Text(l10n.fuelAdd),
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, _records, _tabs]),
      builder: (context, _) {
        final vehicle = widget.garage.vehicleById(widget.vehicleId);
        return Scaffold(
          appBar: AppBar(
            title: Semantics(
              header: true,
              child: Text(
                vehicle == null
                    ? l10n.fuelLogTitle
                    : energyLogTitle(l10n, vehicle.details.vehicleType),
              ),
            ),
          ),
          floatingActionButton:
              vehicle != null && vehicle.isActive && _records.hasLoaded
              ? _addButton(l10n, vehicle)
              : null,
          body: SafeArea(
            child: vehicle == null
                ? Center(child: Text(l10n.vehicleUnavailable))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      AppSpacing.page,
                      AppSpacing.page,
                      96,
                    ),
                    children: [ContentWidth(child: _content(l10n, vehicle))],
                  ),
          ),
        );
      },
    );
  }

  Widget _content(AppLocalizations l10n, Vehicle vehicle) {
    final theme = Theme.of(context);
    final header = <Widget>[
      Text(vehicle.displayName, style: theme.textTheme.titleLarge),
      const SizedBox(height: AppSpacing.md),
      if (vehicle.isArchived) ...[
        MessageBanner.info(
          message: l10n.recordsArchivedReadOnly,
          icon: Icons.inventory_2_outlined,
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    ];
    Widget page(ContentPhase phase, Widget body) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...header,
        ContentFade(phase: phase, child: body),
      ],
    );
    if (_records.isLoading) {
      return page(ContentPhase.loading, const RecordsLoadingView());
    }
    if (_records.failure != null) {
      return page(
        ContentPhase.error,
        RecordsErrorView(failure: _records.failure!, onRetry: _records.retry),
      );
    }
    final type = vehicle.details.vehicleType;
    return page(
      ContentPhase.content,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (type.showsEnergyCost)
            ..._plugInHybrid(l10n, vehicle)
          else if (type.canCharge)
            ..._electric(l10n, vehicle)
          else
            ..._refuelled(l10n, vehicle),
        ],
      ),
    );
  }

  List<Widget> _refuelled(AppLocalizations l10n, Vehicle vehicle) {
    final consumption = _records.consumption;
    return [
      ConsumptionCard(consumption: consumption),
      const SizedBox(height: AppSpacing.md),
      TrendCard.fuel(consumption.trend),
      const SizedBox(height: AppSpacing.lg),
      _refuels(
        l10n,
        vehicle,
        consumption: consumption,
        excludedNotes: {
          for (final id in FuelConsumption.decreasedRecordIds(
            _records.fuel.items,
          ))
            id: l10n.fuelExcludedDecrease,
        },
      ),
      // Charges from before the type was changed.
      if (_records.charging.items.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.lg),
        _charges(l10n, vehicle),
      ],
    ];
  }

  List<Widget> _electric(AppLocalizations l10n, Vehicle vehicle) {
    final capacity = vehicle.details.batteryCapacityKwh;
    final consumption = _records.electricConsumption(capacity);
    return [
      ElectricConsumptionCard(
        consumption: consumption,
        hasCapacity: capacity != null,
        onAddCapacity: vehicle.isActive
            ? () => Navigator.of(context).push(
                VehicleFormScreen.route(
                  services: widget.services,
                  ownerId: widget.garage.ownerId,
                  vehicle: vehicle,
                ),
              )
            : null,
      ),
      const SizedBox(height: AppSpacing.md),
      TrendCard.electric(consumption.trend),
      const SizedBox(height: AppSpacing.lg),
      _charges(
        l10n,
        vehicle,
        consumption: consumption,
        excludedNotes: {
          for (final id in ElectricConsumption.decreasedRecordIds(
            _records.charging.items,
          ))
            id: l10n.fuelExcludedDecrease,
        },
      ),
      // Refuels from before the type was changed.
      if (_records.fuel.items.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.lg),
        _refuels(l10n, vehicle),
      ],
    ];
  }

  List<Widget> _plugInHybrid(AppLocalizations l10n, Vehicle vehicle) {
    final starts = EnergyCost.rangeStartKeys(
      _records.fuel.items,
      _records.charging.items,
    );
    Map<String, String> notes(Iterable<String> ids, {required bool isCharge}) =>
        {
          for (final id in ids)
            if (starts.contains(EnergyCost.keyOf(id, isCharge: isCharge)))
              id: l10n.energyRangeStart,
        };
    return [
      EnergyCostCard(cost: _records.energyCost),
      const SizedBox(height: AppSpacing.md),
      TabBar(
        controller: _tabs,
        tabs: [
          Tab(
            key: const Key('fuel.tab.refuels'),
            height: 48,
            text: l10n.fuelHistoryTitle,
          ),
          Tab(
            key: const Key('fuel.tab.charging'),
            height: 48,
            text: l10n.chargingHistoryTitle,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      if (_tabs.index == 0)
        _refuels(
          l10n,
          vehicle,
          excludedNotes: notes(
            _records.fuel.items.map((r) => r.id),
            isCharge: false,
          ),
        )
      else
        _charges(
          l10n,
          vehicle,
          excludedNotes: notes(
            _records.charging.items.map((r) => r.id),
            isCharge: true,
          ),
        ),
    ];
  }

  Widget _refuels(
    AppLocalizations l10n,
    Vehicle vehicle, {
    FuelConsumption? consumption,
    Map<String, String> excludedNotes = const {},
  }) => RefuelHistory(
    records: _records.fuelNewestFirst,
    consumption: consumption,
    excludedNotes: excludedNotes,
    onOpen: vehicle.isActive ? (r) => _openRefuel(vehicle, r) : null,
    empty: RecordsEmptyState(
      key: const Key('fuel.empty'),
      icon: Icons.local_gas_station_outlined,
      title: l10n.fuelEmptyTitle,
      body: !vehicle.isActive
          ? l10n.fuelEmptyArchivedBody
          : vehicle.details.vehicleType.showsEnergyCost
          ? l10n.energyEmptyBody
          : l10n.fuelEmptyBody,
      actionLabel: vehicle.isActive ? l10n.fuelAdd : null,
      actionKey: const Key('fuel.emptyAdd'),
      onAction: vehicle.isActive ? () => _openRefuel(vehicle) : null,
    ),
  );

  Widget _charges(
    AppLocalizations l10n,
    Vehicle vehicle, {
    ElectricConsumption? consumption,
    Map<String, String> excludedNotes = const {},
  }) => ChargingHistory(
    records: _records.chargesNewestFirst,
    consumption: consumption,
    excludedNotes: excludedNotes,
    onOpen: vehicle.isActive ? (r) => _openCharge(vehicle, r) : null,
    empty: RecordsEmptyState(
      key: const Key('charging.empty'),
      icon: Icons.ev_station_outlined,
      title: l10n.chargingEmptyTitle,
      body: !vehicle.isActive
          ? l10n.chargingEmptyArchivedBody
          : vehicle.details.vehicleType.showsEnergyCost
          ? l10n.energyEmptyBody
          : l10n.chargingEmptyBody,
      actionLabel: vehicle.isActive ? l10n.chargingAdd : null,
      actionKey: const Key('charging.emptyAdd'),
      onAction: vehicle.isActive ? () => _openCharge(vehicle) : null,
    ),
  );
}

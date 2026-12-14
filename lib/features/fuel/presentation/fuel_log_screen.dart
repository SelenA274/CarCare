import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../expenses/application/vehicle_records_controller.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/fuel_consumption.dart';
import '../domain/fuel_record.dart';
import 'fuel_form_screen.dart';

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
      vehicleId: vehicle.id,
      vehicleName: vehicle.displayName,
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

/// SCR-08 – Fuel log of one vehicle: consumption card ("Not enough data
/// yet" until there is a result), trend (from two results), refuel history
/// and add (FUEL-FR-01 … 07).
class FuelLogScreen extends StatefulWidget {
  const FuelLogScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
  }) => MaterialPageRoute<void>(
    builder: (_) =>
        FuelLogScreen(garage: garage, services: services, vehicleId: vehicleId),
  );

  @override
  State<FuelLogScreen> createState() => _FuelLogScreenState();
}

class _FuelLogScreenState extends State<FuelLogScreen> {
  late final VehicleRecordsController _records = VehicleRecordsController(
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.vehicleId,
    kinds: const {VehicleRecordKind.fuel},
  );

  @override
  void dispose() {
    _records.dispose();
    super.dispose();
  }

  void _open(Vehicle vehicle, [FuelRecord? record]) => openFuelForm(
    context,
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicle: vehicle,
    record: record,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, _records]),
      builder: (context, _) {
        final vehicle = widget.garage.vehicleById(widget.vehicleId);
        final canAdd = vehicle != null && vehicle.isActive;
        return Scaffold(
          appBar: AppBar(
            title: Semantics(header: true, child: Text(l10n.fuelLogTitle)),
          ),
          floatingActionButton: canAdd && _records.hasLoaded
              ? FloatingActionButton.extended(
                  key: const Key('fuel.add'),
                  onPressed: () => _open(vehicle),
                  icon: const Icon(Icons.local_gas_station_outlined),
                  label: Text(l10n.fuelAdd),
                )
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
    if (_records.isLoading) {
      return Column(children: [...header, const RecordsLoadingView()]);
    }
    if (_records.failure != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...header,
          RecordsErrorView(failure: _records.failure!, onRetry: _records.retry),
        ],
      );
    }
    final records = _records.fuelNewestFirst;
    final consumption = _records.consumption;
    final excluded = FuelConsumption.decreasedRecordIds(records);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...header,
        ConsumptionCard(consumption: consumption),
        const SizedBox(height: AppSpacing.md),
        TrendCard(consumption: consumption),
        const SizedBox(height: AppSpacing.lg),
        Semantics(
          header: true,
          child: Text(
            l10n.fuelHistoryTitle,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (records.isEmpty)
          RecordsEmptyState(
            key: const Key('fuel.empty'),
            icon: Icons.local_gas_station_outlined,
            title: l10n.fuelEmptyTitle,
            body: vehicle.isActive
                ? l10n.fuelEmptyBody
                : l10n.fuelEmptyArchivedBody,
            actionLabel: vehicle.isActive ? l10n.fuelAdd : null,
            actionKey: const Key('fuel.emptyAdd'),
            onAction: vehicle.isActive ? () => _open(vehicle) : null,
          )
        else
          for (final r in records) ...[
            _FuelTile(
              record: r,
              result: consumption.resultFor(r.id),
              excluded: excluded.contains(r.id),
              onTap: vehicle.isActive ? () => _open(vehicle, r) : null,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

/// Latest consumption, or "Not enough data yet" (FUEL-FR-06). Never shows
/// an invented value.
class ConsumptionCard extends StatelessWidget {
  const ConsumptionCard({super.key, required this.consumption});

  final FuelConsumption consumption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final latest = consumption.latest;
    return SectionCard(
      key: const Key('fuel.consumption'),
      title: l10n.fuelConsumptionTitle,
      child: latest == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.fuelNotEnoughData,
                  key: const Key('fuel.notEnoughData'),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.fuelNotEnoughDataBody,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            )
          : MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.fuelLatestConsumption,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    ltr(l10n.formatKmPerLiter(latest.kmPerLiter)),
                    key: const Key('fuel.latestValue'),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${l10n.formatDate(latest.date)} · '
                    '${ltr(l10n.formatKm(latest.distanceKm))} · '
                    '${ltr(l10n.formatLiters(latest.liters))}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Trend from two valid results (FUEL-FR-07): average, change from the
/// previous result and a small chart. With fewer results it says so.
class TrendCard extends StatelessWidget {
  const TrendCard({super.key, required this.consumption});

  final FuelConsumption consumption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final trend = consumption.trend;
    if (trend == null) {
      return SectionCard(
        key: const Key('fuel.trend'),
        title: l10n.fuelTrendTitle,
        child: Text(
          l10n.fuelTrendNotEnough,
          key: const Key('fuel.trendNotEnough'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final change = trend.changePercent;
    final direction = change.abs() < 0.05
        ? l10n.fuelTrendSame
        : change > 0
        ? l10n.fuelTrendBetter
        : l10n.fuelTrendWorse;
    final shown = trend.results.length > 12
        ? trend.results.sublist(trend.results.length - 12)
        : trend.results;
    return SectionCard(
      key: const Key('fuel.trend'),
      title: l10n.fuelTrendTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledValue(
            key: const Key('fuel.trendAverage'),
            label: l10n.fuelTrendAverage,
            value: l10n.formatKmPerLiter(trend.averageKmPerLiter),
            isLtr: true,
          ),
          LabeledValue(
            key: const Key('fuel.trendChange'),
            label: l10n.fuelTrendChange,
            value: '$direction ${ltr(l10n.formatPercentChange(change))}',
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            label: l10n.fuelTrendChartLabel('${shown.length}'),
            child: ExcludeSemantics(
              child: SizedBox(
                height: 120,
                child: Directionality(
                  // Time runs left to right in the chart in both languages.
                  textDirection: TextDirection.ltr,
                  child: CustomPaint(
                    painter: _TrendPainter(
                      values: [for (final r in shown) r.kmPerLiter],
                      line: theme.colorScheme.primary,
                      grid: theme.colorScheme.outlineVariant,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.values, required this.line, required this.grid});

  final List<double> values;
  final Color line;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = maxV - minV == 0 ? 1.0 : maxV - minV;
    const pad = 8.0;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = pad + (size.height - 2 * pad) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    Offset point(int i) => Offset(
      pad + (size.width - 2 * pad) * i / (values.length - 1),
      size.height - pad - (size.height - 2 * pad) * (values[i] - minV) / span,
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = line;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(point(i), 4, dot);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values || old.line != line || old.grid != grid;
}

class _FuelTile extends StatelessWidget {
  const _FuelTile({
    required this.record,
    required this.result,
    required this.excluded,
    required this.onTap,
  });

  final FuelRecord record;
  final ConsumptionResult? result;
  final bool excluded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = record.details;
    final r = result;
    return Card(
      key: Key('fuel.record.${record.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: const Icon(Icons.local_gas_station_outlined),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.formatDate(d.date),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${ltr(l10n.formatLiters(d.liters))} · '
                      '${ltr(l10n.formatKm(d.odometerKm))}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        RecordTag(
                          label: d.fullTank
                              ? l10n.fuelFullTag
                              : l10n.fuelPartialTag,
                          icon: d.fullTank
                              ? Icons.battery_full
                              : Icons.battery_3_bar,
                        ),
                        if (r != null)
                          RecordTag(
                            key: Key('fuel.result.${record.id}'),
                            label: ltr(l10n.formatKmPerLiter(r.kmPerLiter)),
                            icon: Icons.speed,
                            emphasis: true,
                          ),
                        if (excluded)
                          RecordTag(
                            label: l10n.fuelExcludedDecrease,
                            icon: Icons.warning_amber_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // At most 40% of the row; long amounts wrap instead of
              // overflowing on small screens with large text.
              Flexible(
                flex: 2,
                child: Text(
                  ltr(l10n.formatMoney(d.amountAgorot)),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

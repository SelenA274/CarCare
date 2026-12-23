import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/charging_record.dart';
import '../domain/electric_consumption.dart';
import '../domain/energy_cost.dart';
import 'energy_form_parts.dart';
import '../../../shared/widgets/animated_amount.dart';

/// Latest electricity consumption of an electric vehicle (FUEL-FR-17/18).
/// Without a result it says why: no battery capacity (with a button to add
/// it), or not enough data yet. Never shows an invented value.
class ElectricConsumptionCard extends StatelessWidget {
  const ElectricConsumptionCard({
    super.key,
    required this.consumption,
    required this.hasCapacity,
    required this.onAddCapacity,
  });

  final ElectricConsumption consumption;
  final bool hasCapacity;

  /// Opens the vehicle form; `null` while the vehicle is archived.
  final VoidCallback? onAddCapacity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final latest = consumption.latest;
    return SectionCard(
      key: const Key('charging.consumption'),
      title: l10n.electricConsumptionTitle,
      child: latest != null
          ? _Value(
              valueKey: const Key('charging.latestValue'),
              label: l10n.fuelLatestConsumption,
              value: latest.kwhPer100Km,
              format: (value) => isolated(l10n.formatKwhPer100Km(value)),
              details:
                  '${l10n.formatDate(latest.date)} · '
                  '${isolated(l10n.formatKm(latest.distanceKm))} · '
                  '${isolated(l10n.formatKwh(latest.usedKwh))}',
            )
          : _NoValue(
              titleKey: Key(
                hasCapacity ? 'charging.notEnoughData' : 'charging.noCapacity',
              ),
              title: hasCapacity
                  ? l10n.fuelNotEnoughData
                  : l10n.electricNoCapacityTitle,
              body: hasCapacity
                  ? l10n.electricNotEnoughDataBody
                  : l10n.electricNoCapacityBody,
              action: hasCapacity || onAddCapacity == null
                  ? null
                  : AppSecondaryButton(
                      key: const Key('charging.addCapacity'),
                      label: l10n.electricAddCapacity,
                      icon: Icons.battery_charging_full_outlined,
                      onPressed: onAddCapacity,
                    ),
            ),
    );
  }
}

/// Estimated energy cost of a plug-in hybrid in ₪ per 100 km
/// (FUEL-FR-19).
class EnergyCostCard extends StatelessWidget {
  const EnergyCostCard({super.key, required this.cost});

  final EnergyCost? cost;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = cost;
    return SectionCard(
      key: const Key('energy.cost'),
      title: l10n.energyCostTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c == null)
            _NoValue(
              titleKey: const Key('energy.notEnoughData'),
              title: l10n.fuelNotEnoughData,
              body: l10n.energyCostNotEnoughBody,
            )
          else
            _Value(
              valueKey: const Key('energy.costValue'),
              label: l10n.energyCostEstimate,
              value: c.agorotPer100Km.toDouble(),
              format: (value) => l10n.formatCostPer100Km(value.round()),
              details:
                  '${l10n.expensesRangeValue(l10n.formatDate(c.from), l10n.formatDate(c.to))} · '
                  '${isolated(l10n.formatKm(c.distanceKm))} · '
                  '${ltr(l10n.formatMoney(c.costAgorot))}',
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.energyCostNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value({
    required this.valueKey,
    required this.label,
    required this.value,
    required this.format,
    required this.details,
  });

  final Key valueKey;
  final String label;
  final double value;
  final String Function(double value) format;
  final String details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          AnimatedAmount(
            value: value,
            format: format,
            textKey: valueKey,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: AppFontWeights.strong,
            ),
          ),
          Text(
            details,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

class _NoValue extends StatelessWidget {
  const _NoValue({
    required this.titleKey,
    required this.title,
    required this.body,
    this.action,
  });

  final Key titleKey;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, key: titleKey, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          body,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (action != null) ...[const SizedBox(height: AppSpacing.md), action!],
      ],
    );
  }
}

/// The charges of a vehicle, newest first, or [empty].
class ChargingHistory extends StatelessWidget {
  const ChargingHistory({
    super.key,
    required this.records,
    required this.empty,
    required this.onOpen,
    this.consumption,
    this.excludedNotes = const {},
  });

  final List<ChargingRecord> records;
  final Widget empty;

  /// Opens a charge for editing; `null` while the vehicle is archived.
  final ValueChanged<ChargingRecord>? onOpen;

  /// Shows each charge's kWh/100 km result; `null` for types without one.
  final ElectricConsumption? consumption;

  /// By record id: why a charge is not used in the calculation.
  final Map<String, String> excludedNotes;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            AppLocalizations.of(context).chargingHistoryTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (records.isEmpty) empty,
        for (final r in records) ...[
          _ChargingTile(
            record: r,
            result: consumption?.resultFor(r.id),
            excludedNote: excludedNotes[r.id],
            onTap: open == null ? null : () => open(r),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _ChargingTile extends StatelessWidget {
  const _ChargingTile({
    required this.record,
    required this.result,
    required this.excludedNote,
    required this.onTap,
  });

  final ChargingRecord record;
  final ElectricResult? result;
  final String? excludedNote;
  final VoidCallback? onTap;

  static IconData _icon(ChargingLocation location) => switch (location) {
    ChargingLocation.home => Icons.home_outlined,
    ChargingLocation.publicStation => Icons.ev_station_outlined,
    ChargingLocation.other => Icons.place_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = record.details;
    final r = result;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      key: Key('charging.record.${record.id}'),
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
                  child: const Icon(Icons.bolt_outlined),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.formatDate(d.chargedAt)} · '
                      '${ltr(l10n.formatTime(d.chargedAt.hour, d.chargedAt.minute))}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${isolated(l10n.formatKwh(d.energyKwh))} · '
                      '${isolated(l10n.formatKm(d.odometerKm))}',
                      style: muted,
                    ),
                    Text(
                      l10n.chargingBatteryRange(
                        '${d.batteryBefore}',
                        '${d.batteryAfter}',
                      ),
                      style: muted,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        RecordTag(
                          label: l10n.chargingLocationName(d.location),
                          icon: _icon(d.location),
                        ),
                        if (r != null)
                          RecordTag(
                            key: Key('charging.result.${record.id}'),
                            label: isolated(
                              l10n.formatKwhPer100Km(r.kwhPer100Km),
                            ),
                            icon: Icons.speed,
                            emphasis: true,
                          ),
                        if (excludedNote != null)
                          RecordTag(
                            label: excludedNote!,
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
                    fontWeight: AppFontWeights.strong,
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

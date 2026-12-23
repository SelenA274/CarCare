import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/fuel_consumption.dart';
import '../domain/fuel_record.dart';
import '../../../shared/widgets/animated_amount.dart';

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
                  AnimatedAmount(
                    value: latest.kmPerLiter,
                    format: (value) => isolated(l10n.formatKmPerLiter(value)),
                    textKey: const Key('fuel.latestValue'),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: AppFontWeights.strong,
                    ),
                  ),
                  Text(
                    '${l10n.formatDate(latest.date)} · '
                    '${isolated(l10n.formatKm(latest.distanceKm))} · '
                    '${isolated(l10n.formatLiters(latest.liters))}',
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

/// The refuels of a vehicle, newest first, or [empty].
class RefuelHistory extends StatelessWidget {
  const RefuelHistory({
    super.key,
    required this.records,
    required this.empty,
    required this.onOpen,
    this.consumption,
    this.excludedNotes = const {},
  });

  final List<FuelRecord> records;
  final Widget empty;

  /// Opens a refuel for editing; `null` while the vehicle is archived.
  final ValueChanged<FuelRecord>? onOpen;

  /// Shows each refuel's km/L result; `null` for types without one.
  final FuelConsumption? consumption;

  /// By record id: why a refuel is not used in the calculation.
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
            AppLocalizations.of(context).fuelHistoryTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (records.isEmpty) empty,
        for (final r in records) ...[
          _FuelTile(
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

class _FuelTile extends StatelessWidget {
  const _FuelTile({
    required this.record,
    required this.result,
    required this.excludedNote,
    required this.onTap,
  });

  final FuelRecord record;
  final ConsumptionResult? result;

  /// Why the refuel is not used in the calculation, or `null`.
  final String? excludedNote;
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
                      '${l10n.formatDate(d.refueledAt)} · '
                      '${ltr(l10n.formatTime(d.refueledAt.hour, d.refueledAt.minute))}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${isolated(l10n.formatLiters(d.liters))} · '
                      '${isolated(l10n.formatKm(d.odometerKm))}',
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
                              ? Icons.local_gas_station
                              : Icons.local_gas_station_outlined,
                        ),
                        if (r != null)
                          RecordTag(
                            key: Key('fuel.result.${record.id}'),
                            label: isolated(
                              l10n.formatKmPerLiter(r.kmPerLiter),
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

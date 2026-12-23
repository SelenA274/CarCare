import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../expenses/application/vehicle_records_controller.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_details_screen.dart';
import 'maintenance_flows.dart';
import 'maintenance_messages.dart';
import '../../../app/motion.dart';

/// SCR-06 – Maintenance history of one vehicle (MNT-FR-01 … 08): records
/// newest first with count and total cost, add (+), open details.
///
/// An archived vehicle's history stays readable but cannot change
/// (GAR-FR-08).
class MaintenanceHistoryScreen extends StatefulWidget {
  const MaintenanceHistoryScreen({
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
    builder: (_) => MaintenanceHistoryScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
    ),
  );

  @override
  State<MaintenanceHistoryScreen> createState() =>
      _MaintenanceHistoryScreenState();
}

class _MaintenanceHistoryScreenState extends State<MaintenanceHistoryScreen> {
  late final VehicleRecordsController _records = VehicleRecordsController(
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.vehicleId,
    kinds: const {VehicleRecordKind.maintenance},
  );

  @override
  void dispose() {
    _records.dispose();
    super.dispose();
  }

  void _add(Vehicle vehicle) => openMaintenanceForm(
    context,
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicle: vehicle,
  );

  void _open(MaintenanceRecord record) => Navigator.of(context).push(
    MaintenanceDetailsScreen.route(
      garage: widget.garage,
      services: widget.services,
      vehicleId: widget.vehicleId,
      recordId: record.id,
    ),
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
            title: Semantics(
              header: true,
              child: Text(l10n.maintenanceHistoryTitle),
            ),
          ),
          floatingActionButton: canAdd && _records.hasLoaded
              ? FloatingActionButton.extended(
                  key: const Key('maintenance.add'),
                  onPressed: () => _add(vehicle),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.maintenanceAdd),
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
    final failure = _records.failure;
    if (failure != null) {
      return page(
        ContentPhase.error,
        RecordsErrorView(failure: failure, onRetry: _records.retry),
      );
    }
    final records = _records.maintenanceNewestFirst;
    final totals = MaintenanceTotals.of(records);
    return page(
      records.isEmpty ? ContentPhase.empty : ContentPhase.content,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (records.isEmpty)
            RecordsEmptyState(
              key: const Key('maintenance.empty'),
              icon: Icons.build_circle_outlined,
              title: l10n.maintenanceEmptyTitle,
              body: vehicle.isActive
                  ? l10n.maintenanceEmptyBody
                  : l10n.maintenanceEmptyArchivedBody,
              actionLabel: vehicle.isActive ? l10n.maintenanceAdd : null,
              actionKey: const Key('maintenance.emptyAdd'),
              onAction: vehicle.isActive ? () => _add(vehicle) : null,
            )
          else ...[
            AppCard(
              key: const Key('maintenance.summary'),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: l10n.maintenanceCountLabel,
                      value: '${totals.count}',
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      key: const Key('maintenance.total'),
                      label: l10n.maintenanceTotalLabel,
                      value: l10n.formatMoney(totals.costAgorot),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final record in records) ...[
              MaintenanceRecordTile(record: record, onTap: () => _open(record)),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            ltr(value),
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: AppFontWeights.strong,
            ),
          ),
        ],
      ),
    );
  }
}

/// One record in a list: type, date, mileage, cost, source and attachment
/// marker. Read by screen readers as one item (MNT-NFR-04).
class MaintenanceRecordTile extends StatelessWidget {
  const MaintenanceRecordTile({
    super.key,
    required this.record,
    required this.onTap,
  });

  final MaintenanceRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = record.details;
    final subtitle = [
      l10n.formatDate(d.date),
      if (d.odometerKm != null) ltr(l10n.formatKm(d.odometerKm!)),
    ].join(' · ');
    return Card(
      key: Key('maintenance.record.${record.id}'),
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
                  child: Icon(maintenanceTypeIcon(d.type)),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.maintenanceTitle(record),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
                          label: l10n.maintenanceSourceLabel(record.source),
                          icon: record.source == MaintenanceSource.invoice
                              ? Icons.receipt_long_outlined
                              : Icons.edit_outlined,
                          emphasis: record.source == MaintenanceSource.invoice,
                        ),
                        if (record.attachment != null)
                          RecordTag(
                            label: l10n.maintenanceHasAttachment,
                            icon: Icons.attach_file,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // At most 40% of the row; long amounts wrap.
              Flexible(
                flex: 2,
                child: Text(
                  d.costAgorot == null
                      ? l10n.maintenanceNoCost
                      : ltr(l10n.formatMoney(d.costAgorot!)),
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

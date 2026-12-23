import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../expenses/application/vehicle_records_controller.dart';
import '../../invoices/presentation/linked_invoice_view.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_flows.dart';
import 'maintenance_messages.dart';
import 'widgets/attachment_view.dart';
import '../../../app/motion.dart';

/// Details of one maintenance record (MNT-FR-06/07/08): every field, the
/// source label, the original invoice of a record created from one
/// (MNT US03 AC4), the attachment, edit and delete.
class MaintenanceDetailsScreen extends StatefulWidget {
  const MaintenanceDetailsScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
    required this.recordId,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;
  final String recordId;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
    required String recordId,
  }) => MaterialPageRoute<void>(
    builder: (_) => MaintenanceDetailsScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
      recordId: recordId,
    ),
  );

  @override
  State<MaintenanceDetailsScreen> createState() =>
      _MaintenanceDetailsScreenState();
}

class _MaintenanceDetailsScreenState extends State<MaintenanceDetailsScreen> {
  late final VehicleRecordsController _records = VehicleRecordsController(
    services: widget.services,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.vehicleId,
    kinds: const {VehicleRecordKind.maintenance},
  );
  final ActionRunner _deleting = ActionRunner();

  @override
  void dispose() {
    _records.dispose();
    _deleting.dispose();
    super.dispose();
  }

  MaintenanceRecord? get _record {
    for (final r in _records.maintenance.items) {
      if (r.id == widget.recordId) return r;
    }
    return null;
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      key: const Key('maintenance.deleteDialog'),
      title: l10n.maintenanceDeleteTitle,
      body: l10n.maintenanceDeleteBody,
      confirmLabel: l10n.recordDeleteConfirm,
    );
    if (!confirmed || !mounted) return;
    final deleted = await _deleting.run(
      () => widget.services.maintenance.deleteRecord(
        ownerId: widget.garage.ownerId,
        vehicleId: widget.vehicleId,
        recordId: widget.recordId,
      ),
    );
    if (!deleted) return;
    showResultSnackBar(
      messenger,
      key: const Key('maintenance.deleted'),
      message: l10n.maintenanceDeleted,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, _records, _deleting]),
      builder: (context, _) {
        final vehicle = widget.garage.vehicleById(widget.vehicleId);
        final record = _record;
        return PopScope(
          canPop: !_deleting.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: Semantics(
                header: true,
                child: Text(l10n.maintenanceDetailsTitle),
              ),
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  ContentWidth(
                    child: ContentFade(
                      phase: _records.isLoading
                          ? ContentPhase.loading
                          : _records.failure != null
                          ? ContentPhase.error
                          : ContentPhase.content,
                      child: _content(l10n, vehicle, record),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _content(
    AppLocalizations l10n,
    Vehicle? vehicle,
    MaintenanceRecord? record,
  ) {
    if (vehicle == null) return Text(l10n.vehicleUnavailable);
    if (_records.isLoading) return const RecordsLoadingView();
    if (_records.failure != null) {
      return RecordsErrorView(
        failure: _records.failure!,
        onRetry: _records.retry,
      );
    }
    if (record == null) {
      return Text(
        l10n.recordUnavailable,
        key: const Key('maintenance.unavailable'),
      );
    }
    final theme = Theme.of(context);
    final d = record.details;
    final busy = _deleting.isBusy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 26,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                child: Icon(maintenanceTypeIcon(d.type)),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.maintenanceTypeLabel(d.type),
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    vehicle.displayName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: RecordTag(
            key: const Key('maintenance.source'),
            label: l10n.maintenanceSourceLabel(record.source),
            icon: record.source == MaintenanceSource.invoice
                ? Icons.receipt_long_outlined
                : Icons.edit_outlined,
            emphasis: record.source == MaintenanceSource.invoice,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionCard(
          title: l10n.maintenanceDetailsSection,
          child: Column(
            children: [
              LabeledValue(
                label: l10n.recordDateLabel,
                value: l10n.formatDate(d.date),
              ),
              LabeledValue(
                label: l10n.recordOdometerLabel,
                value: d.odometerKm == null
                    ? l10n.vehicleNotSpecified
                    : l10n.formatKm(d.odometerKm!),
                isLtr: d.odometerKm != null,
              ),
              LabeledValue(
                key: const Key('maintenance.cost'),
                label: l10n.recordCostLabel,
                value: d.costAgorot == null
                    ? l10n.vehicleNotSpecified
                    : l10n.formatMoney(d.costAgorot!),
                isLtr: d.costAgorot != null,
              ),
              if (record.source == MaintenanceSource.invoice &&
                  record.invoiceId != null)
                LabeledValue(
                  label: l10n.maintenanceInvoiceLink,
                  value: l10n.maintenanceInvoiceLinked,
                ),
            ],
          ),
        ),
        if (d.description != null) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.maintenanceDescriptionLabel,
            child: SelectableText(d.description!),
          ),
        ],
        if (record.source == MaintenanceSource.invoice &&
            record.invoiceId != null) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.maintenanceInvoiceOriginal,
            child: LinkedInvoiceView(
              key: const Key('maintenance.invoice'),
              services: widget.services,
              ownerId: widget.garage.ownerId,
              vehicleId: widget.vehicleId,
              invoiceId: record.invoiceId!,
              recordId: record.id,
            ),
          ),
        ],
        if (record.attachment != null) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.maintenanceAttachmentLabel,
            child: AttachmentView(
              key: const Key('maintenance.attachment'),
              services: widget.services,
              type: record.attachment!.type,
              path: record.attachment!.path,
              name: record.attachment!.name,
              sizeBytes: record.attachment!.sizeBytes,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (_deleting.failure != null) ...[
          MessageBanner.error(
            key: const Key('maintenance.deleteError'),
            message: l10n.recordDeleteFailed(
              l10n.dataFailureMessage(_deleting.failure!),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (vehicle.isActive) ...[
          AppPrimaryButton(
            key: const Key('maintenance.edit'),
            label: l10n.recordEdit,
            icon: Icons.edit_outlined,
            onPressed: busy
                ? null
                : () => openMaintenanceForm(
                    context,
                    services: widget.services,
                    ownerId: widget.garage.ownerId,
                    vehicle: vehicle,
                    record: record,
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          busy
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.recordDeleting,
                  ),
                )
              : AppSecondaryButton(
                  key: const Key('maintenance.delete'),
                  label: l10n.recordDelete,
                  icon: Icons.delete_outline,
                  onPressed: _delete,
                ),
        ] else
          MessageBanner.info(
            message: l10n.recordsArchivedReadOnly,
            icon: Icons.inventory_2_outlined,
          ),
      ],
    );
  }
}

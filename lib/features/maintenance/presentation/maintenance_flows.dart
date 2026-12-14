import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../reminders/presentation/reminder_flows.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_rules.dart';
import 'maintenance_form_screen.dart';

/// Opens the record form for [vehicle] (add, or edit [record]) and, after
/// the server confirmed the save, shows the result. After a new periodic
/// service it offers the next-service reminder (MNT-FR-09, FR-036).
///
/// Returns `true` when a record was saved.
Future<bool> openMaintenanceForm(
  BuildContext context, {
  required GarageServices services,
  required String ownerId,
  required Vehicle vehicle,
  MaintenanceRecord? record,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final result = await Navigator.of(context).push(
    MaintenanceFormScreen.route(
      services: services,
      ownerId: ownerId,
      vehicleId: vehicle.id,
      vehicleName: vehicle.displayName,
      record: record,
    ),
  );
  if (result == null) return false;
  showResultSnackBar(
    messenger,
    key: const Key('maintenance.saved'),
    message: l10n.maintenanceSaved,
  );
  if (result.isNew &&
      result.details.type == MaintenanceEventType.periodicService &&
      context.mounted) {
    await offerNextServiceReminder(
      context,
      services: services,
      ownerId: ownerId,
      vehicleId: vehicle.id,
      recordId: result.recordId,
      serviceDate: result.details.date,
    );
  }
  return true;
}

/// The next-service suggestion after a periodic service (FR-036,
/// REM-FR-02): a date 6 months after the service that the user can change.
/// The reminder is created only when the user accepts; "Not now" creates
/// nothing.
Future<void> offerNextServiceReminder(
  BuildContext context, {
  required GarageServices services,
  required String ownerId,
  required String vehicleId,
  required String recordId,
  required DateTime serviceDate,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final dueDate = await showDialog<DateTime>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NextServiceDialog(
      services: services,
      ownerId: ownerId,
      vehicleId: vehicleId,
      recordId: recordId,
      suggested: MaintenanceRules.suggestedNextService(serviceDate),
    ),
  );
  if (dueDate == null) return;
  showResultSnackBar(
    messenger,
    key: const Key('maintenance.reminderSaved'),
    message: l10n.nextServiceSaved(l10n.formatDate(dueDate)),
  );
  // A reminder now exists: the right moment to ask (D6, REM-FR-06).
  if (context.mounted) await askForNotificationsInContext(context, services);
}

class _NextServiceDialog extends StatefulWidget {
  const _NextServiceDialog({
    required this.services,
    required this.ownerId,
    required this.vehicleId,
    required this.recordId,
    required this.suggested,
  });

  final GarageServices services;
  final String ownerId;
  final String vehicleId;
  final String recordId;
  final DateTime suggested;

  @override
  State<_NextServiceDialog> createState() => _NextServiceDialogState();
}

class _NextServiceDialogState extends State<_NextServiceDialog> {
  final ActionRunner _saving = ActionRunner();
  late DateTime _date = widget.suggested;

  @override
  void dispose() {
    _saving.dispose();
    super.dispose();
  }

  Future<void> _changeDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _accept() async {
    final ok = await _saving.run(
      () => widget.services.reminders.saveNextServiceReminder(
        ownerId: widget.ownerId,
        vehicleId: widget.vehicleId,
        recordId: widget.recordId,
        dueDate: _date,
      ),
    );
    if (ok && mounted) Navigator.of(context).pop(_date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _saving,
      builder: (context, _) {
        final busy = _saving.isBusy;
        return PopScope(
          canPop: !busy,
          child: AlertDialog(
            key: const Key('nextService.dialog'),
            icon: const Icon(Icons.notifications_active_outlined),
            title: Text(l10n.nextServiceTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.nextServiceBody),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    l10n.nextServiceDateLabel,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.formatDate(_date),
                    key: const Key('nextService.date'),
                    style: theme.textTheme.titleLarge,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const Key('nextService.changeDate'),
                      onPressed: busy ? null : _changeDate,
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: Text(l10n.nextServiceChangeDate),
                    ),
                  ),
                  if (_saving.failure != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    MessageBanner.error(
                      key: const Key('nextService.error'),
                      message: l10n.nextServiceFailed(
                        l10n.dataFailureMessage(_saving.failure!),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                key: const Key('nextService.decline'),
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.nextServiceDecline),
              ),
              FilledButton(
                key: const Key('nextService.accept'),
                onPressed: busy ? null : _accept,
                child: busy
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          semanticsLabel: l10n.recordSaving,
                        ),
                      )
                    : Text(l10n.nextServiceAccept),
              ),
            ],
          ),
        );
      },
    );
  }
}

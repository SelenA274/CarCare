import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/presentation/data_messages.dart';
import '../../application/vehicle_actions_controller.dart';
import '../../domain/vehicle.dart';
import '../../domain/vehicle_validators.dart';
import '../vehicle_messages.dart';
import '../../../../shared/widgets/result_snack_bar.dart';

// Confirmation, progress and result handling for vehicle actions, shared
// by SCR-03 and SCR-05. Results are reported only after the server
// confirmed them.

/// Asks for confirmation, then archives (GAR-FR-08).
Future<void> confirmAndArchive(
  BuildContext context,
  VehicleActionsController actions,
  Vehicle vehicle,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(
      key: const Key('archive.dialog'),
      icon: Icons.inventory_2_outlined,
      title: l10n.archiveDialogTitle(vehicle.displayName),
      body: l10n.archiveDialogBody,
      confirmLabel: l10n.archiveConfirm,
      confirmKey: const Key('archive.confirm'),
    ),
  );
  if (confirmed != true) return;

  final ok = await actions.archive(vehicle.id);
  final failure = actions.failure;
  if (ok) {
    showResultSnackBar(
      messenger,
      key: const Key('archive.done'),
      message: l10n.archiveDone,
    );
  } else if (failure != null) {
    showResultSnackBar(
      messenger,
      key: const Key('archive.error'),
      message: l10n.archiveFailed(l10n.dataFailureMessage(failure)),
      success: false,
    );
  }
  // Neither: the call was ignored because another action was running.
}

/// Explains the deletion policy and asks for explicit confirmation, then
/// deletes permanently (GAR-FR-09, GAR-AC-08). Cancelling deletes nothing.
///
/// Returns `true` only when the deletion completed.
Future<bool> confirmAndDelete(
  BuildContext context,
  VehicleActionsController actions,
  Vehicle vehicle,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(
      key: const Key('delete.dialog'),
      icon: Icons.delete_forever_outlined,
      title: l10n.deleteDialogTitle(vehicle.displayName),
      body: l10n.deleteDialogBody,
      confirmLabel: l10n.deleteConfirm,
      confirmKey: const Key('delete.confirm'),
      destructive: true,
    ),
  );
  if (confirmed != true) return false;

  while (true) {
    final ok = await _runWithProgress(
      navigator,
      l10n.deleteInProgress,
      () => actions.delete(vehicle.id),
    );
    if (ok) {
      showResultSnackBar(
        messenger,
        key: const Key('delete.done'),
        message: l10n.deleteDone,
      );
      return true;
    }
    final failure = actions.failure;
    // No failure: ignored because another action was running.
    if (failure == null || !navigator.mounted) return false;
    final retry = await showDialog<bool>(
      context: navigator.context,
      builder: (context) => AlertDialog(
        key: const Key('delete.failed'),
        icon: const Icon(Icons.error_outline),
        title: Text(l10n.deleteFailedTitle),
        content: Text(l10n.deleteFailedBody(l10n.dataFailureMessage(failure))),
        actions: [
          TextButton(
            key: const Key('delete.close'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonClose),
          ),
          FilledButton(
            key: const Key('delete.retry'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    );
    if (retry != true) return false;
  }
}

/// Manual odometer update (GAR-FR-06). A negative value is rejected next to
/// the field (GAR-AC-05).
Future<void> showOdometerDialog(
  BuildContext context,
  VehicleActionsController actions,
  Vehicle vehicle,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final updated = await showDialog<bool>(
    context: context,
    builder: (context) => _OdometerDialog(actions: actions, vehicle: vehicle),
  );
  if (updated == true) {
    showResultSnackBar(
      messenger,
      key: const Key('odometer.done'),
      message: l10n.odometerUpdated,
    );
  }
}

/// Shows a blocking progress dialog while [operation] runs.
Future<bool> _runWithProgress(
  NavigatorState navigator,
  String message,
  Future<bool> Function() operation,
) async {
  final dialog = showDialog<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        key: const Key('progress.dialog'),
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: AppSpacing.xl),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
  try {
    return await operation();
  } finally {
    if (navigator.mounted) navigator.pop();
    await dialog;
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.confirmKey,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String confirmLabel;
  final Key confirmKey;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(icon),
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          key: const Key('dialog.cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: confirmKey,
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

class _OdometerDialog extends StatefulWidget {
  const _OdometerDialog({required this.actions, required this.vehicle});

  final VehicleActionsController actions;
  final Vehicle vehicle;

  @override
  State<_OdometerDialog> createState() => _OdometerDialogState();
}

class _OdometerDialogState extends State<_OdometerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: widget.vehicle.details.odometerKm?.toString() ?? '',
  );

  @override
  void initState() {
    super.initState();
    widget.actions.clearFailure();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.actions.isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final value = VehicleValidators.parseOdometer(_controller.text);
    if (value == null) return;
    final ok = await widget.actions.updateOdometer(widget.vehicle.id, value);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.actions,
      builder: (context, _) {
        final busy = widget.actions.isBusy;
        final failure = widget.actions.failure;
        return PopScope(
          canPop: !busy,
          child: AlertDialog(
            key: const Key('odometer.dialog'),
            title: Text(l10n.vehicleActionUpdateOdometer),
            content: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const Key('odometer.field'),
                    controller: _controller,
                    enabled: !busy,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                    ),
                    textDirection: TextDirection.ltr,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                      LengthLimitingTextInputFormatter(
                        VehicleValidators.odometerMaxLength,
                      ),
                    ],
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    validator: (value) {
                      final error = VehicleValidators.odometer(value);
                      if (error != null) {
                        return l10n.vehicleFieldErrorMessage(error);
                      }
                      if ((value ?? '').trim().isEmpty) {
                        return l10n.vehicleOdometerInvalid;
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: l10n.vehicleOdometerLabel,
                    ),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      l10n.odometerUpdateFailed(
                        l10n.dataFailureMessage(failure),
                      ),
                      key: const Key('odometer.error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                key: const Key('odometer.cancel'),
                onPressed: busy ? null : () => Navigator.of(context).pop(false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: const Key('odometer.save'),
                onPressed: busy ? null : _submit,
                child: busy
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          semanticsLabel: l10n.vehicleFormSaving,
                        ),
                      )
                    : Text(l10n.odometerDialogSave),
              ),
            ],
          ),
        );
      },
    );
  }
}

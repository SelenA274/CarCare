import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/ai/ai_service.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../../shared/presentation/ai_messages.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../maintenance/domain/maintenance_validators.dart';
import '../../maintenance/presentation/maintenance_flows.dart';
import '../../maintenance/presentation/maintenance_messages.dart';
import '../../maintenance/presentation/widgets/attachment_view.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/invoice_scan_controller.dart';
import '../domain/invoice_extraction.dart';
import '../../../app/motion.dart';

/// How SCR-12 ended.
sealed class InvoiceScanOutcome {
  const InvoiceScanOutcome();
}

/// The user confirmed: the record was created (INV-FR-06).
final class InvoiceScanSaved extends InvoiceScanOutcome {
  const InvoiceScanSaved({
    required this.vehicleId,
    required this.recordId,
    required this.details,
  });
  final String vehicleId;
  final String recordId;
  final MaintenanceDetails details;
}

/// The user chose to enter the record by hand (INV-FR-08/09/10).
final class InvoiceScanManualEntry extends InvoiceScanOutcome {
  const InvoiceScanManualEntry(this.vehicleId);
  final String vehicleId;
}

/// Opens SCR-12 for [vehicle] (INV-FR-11) and handles its outcome: a
/// confirmation message (and, after a periodic service, the next-service
/// suggestion as for any periodic service, FR-036), or the maintenance
/// form for manual entry.
Future<void> openInvoiceScan(
  BuildContext context, {
  required GarageController garage,
  required GarageServices services,
  required Vehicle vehicle,
}) async {
  if (services.invoiceScanning == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final outcome = await Navigator.of(context).push(
    InvoiceScanScreen.route(
      garage: garage,
      services: services,
      initialVehicleId: vehicle.id,
    ),
  );
  if (!context.mounted) return;
  switch (outcome) {
    case null:
      return;
    case InvoiceScanSaved(:final vehicleId, :final recordId, :final details):
      showResultSnackBar(
        messenger,
        key: const Key('invoice.saved'),
        message: l10n.invoiceSaved,
      );
      if (details.type == MaintenanceEventType.periodicService) {
        await offerNextServiceReminder(
          context,
          services: services,
          ownerId: garage.ownerId,
          vehicleId: vehicleId,
          recordId: recordId,
          serviceDate: details.date,
        );
      }
    case InvoiceScanManualEntry(:final vehicleId):
      final target = garage.vehicleById(vehicleId) ?? vehicle;
      await openMaintenanceForm(
        context,
        services: services,
        ownerId: garage.ownerId,
        vehicle: target,
      );
  }
}

/// SCR-12 – Invoice scanning (INV §6.1, W12, W12b).
class InvoiceScanScreen extends StatefulWidget {
  const InvoiceScanScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.initialVehicleId,
  });

  final GarageController garage;
  final GarageServices services;
  final String initialVehicleId;

  static Route<InvoiceScanOutcome> route({
    required GarageController garage,
    required GarageServices services,
    required String initialVehicleId,
  }) => MaterialPageRoute<InvoiceScanOutcome>(
    builder: (_) => InvoiceScanScreen(
      garage: garage,
      services: services,
      initialVehicleId: initialVehicleId,
    ),
  );

  @override
  State<InvoiceScanScreen> createState() => _InvoiceScanScreenState();
}

class _InvoiceScanScreenState extends State<InvoiceScanScreen> {
  late final InvoiceScanController _controller = InvoiceScanController(
    services: widget.services.invoiceScanning!,
    fileStore: widget.services.fileStore,
    picker: widget.services.picker,
    ownerId: widget.garage.ownerId,
    vehicleId: widget.initialVehicleId,
  );

  @override
  void dispose() {
    // Leaving without confirming creates no record (INV-FR-05).
    _controller.discard();
    _controller.dispose();
    super.dispose();
  }

  void _manualEntry() =>
      Navigator.of(context).pop(InvoiceScanManualEntry(_controller.vehicleId));

  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('invoice.discardDialog'),
        title: Text(l10n.invoiceDiscardTitle),
        content: Text(l10n.invoiceDiscardBody),
        actions: [
          TextButton(
            key: const Key('invoice.keepReviewing'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.invoiceKeepReviewing),
          ),
          TextButton(
            key: const Key('invoice.discardConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.invoiceDiscardConfirm),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final step = _controller.step;
        final inReview = step == InvoiceScanStep.review;
        return PopScope(
          // The review asks before leaving; nothing can leave mid-save.
          canPop: !inReview,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || _controller.isSaving) return;
            _confirmLeave();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Semantics(
                header: true,
                child: Text(l10n.invoiceScanTitle),
              ),
            ),
            body: SafeArea(
              child: ContentFade(
                // Checking and reading are one wait for the user.
                phase: step == InvoiceScanStep.checkingConsent
                    ? InvoiceScanStep.processing
                    : step,
                child: inReview
                    ? _ReviewForm(
                        controller: _controller,
                        services: widget.services,
                        vehicleName: _vehicleName(),
                        onCancel: () => Navigator.of(context).pop(),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(AppSpacing.page),
                        children: [ContentWidth(child: _body(context, l10n))],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _vehicleName() =>
      widget.garage.vehicleById(_controller.vehicleId)?.displayName ?? '';

  Widget _body(BuildContext context, AppLocalizations l10n) =>
      switch (_controller.step) {
        InvoiceScanStep.choose => _ChooseStep(
          controller: _controller,
          garage: widget.garage,
          onManualEntry: _manualEntry,
        ),
        InvoiceScanStep.checkingConsent || InvoiceScanStep.processing =>
          _ProcessingStep(controller: _controller, onManualEntry: _manualEntry),
        InvoiceScanStep.consent => _ConsentStep(controller: _controller),
        InvoiceScanStep.declined => _DeclinedStep(
          controller: _controller,
          onManualEntry: _manualEntry,
        ),
        InvoiceScanStep.review ||
        InvoiceScanStep.saved => const SizedBox.shrink(),
      };
}

/// Vehicle, then camera / gallery / file (INV-FR-01, INV-FR-09).
class _ChooseStep extends StatelessWidget {
  const _ChooseStep({
    required this.controller,
    required this.garage,
    required this.onManualEntry,
  });

  final InvoiceScanController controller;
  final GarageController garage;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final busy = controller.isPicking;
    final vehicles = garage.activeVehicles;
    final failure = controller.pickFailure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: const Key('invoice.vehicle'),
          initialValue: controller.vehicleId,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.invoiceVehicleLabel),
          onChanged: busy
              ? null
              : (id) {
                  if (id != null) controller.selectVehicle(id);
                },
          items: [
            for (final v in vehicles)
              DropdownMenuItem(
                value: v.id,
                child: Text(v.displayName, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          l10n.invoiceChooseIntro,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (!controller.isAvailable)
          MessageBanner.info(
            key: const Key('invoice.unavailable'),
            message: l10n.invoiceUnavailable,
            icon: Icons.info_outline,
          )
        else ...[
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (controller.supportsCamera) ...[
            AppPrimaryButton(
              key: const Key('invoice.takePhoto'),
              label: l10n.invoiceTakePhoto,
              icon: Icons.photo_camera_outlined,
              onPressed: busy
                  ? null
                  : () => controller.pick(InvoiceSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppSecondaryButton(
            key: const Key('invoice.chooseImage'),
            label: l10n.vehicleImageChooseFromGallery,
            icon: Icons.photo_library_outlined,
            onPressed: busy
                ? null
                : () => controller.pick(InvoiceSource.gallery),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('invoice.chooseFile'),
            label: l10n.maintenanceAttachmentChooseFile,
            icon: Icons.attach_file,
            onPressed: busy ? null : () => controller.pick(InvoiceSource.files),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.invoiceFileHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          MessageBanner.error(
            key: const Key('invoice.pickError'),
            message: failure == DataFailure.cameraUnavailable
                ? l10n.invoiceCameraDenied
                : l10n.dataFailureMessage(failure),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        TextButton.icon(
          key: const Key('invoice.manualEntry'),
          onPressed: busy ? null : onManualEntry,
          icon: const Icon(Icons.edit_outlined),
          label: Text(l10n.invoiceEnterManually),
        ),
      ],
    );
  }
}

/// W12b – the privacy notice before the first invoice is sent (INV-FR-07).
class _ConsentStep extends StatelessWidget {
  const _ConsentStep({required this.controller});

  final InvoiceScanController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final saving = controller.isSavingConsent;
    final failure = controller.dataFailure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          key: const Key('invoice.privacyNotice'),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.privacy_tip_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.invoicePrivacyTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.invoicePrivacyBody, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          MessageBanner.error(
            key: const Key('invoice.consentError'),
            message: l10n.recordSaveFailed(l10n.dataFailureMessage(failure)),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AppPrimaryButton(
          key: const Key('invoice.consentAgree'),
          label: l10n.invoicePrivacyAgree,
          icon: Icons.check,
          isLoading: saving,
          loadingSemanticsLabel: l10n.recordSaving,
          onPressed: () => controller.answerConsent(granted: true),
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          key: const Key('invoice.consentDecline'),
          label: l10n.invoicePrivacyDecline,
          onPressed: saving
              ? null
              : () => controller.answerConsent(granted: false),
        ),
      ],
    );
  }
}

/// INV-FR-08: without consent nothing is sent; manual entry is offered.
class _DeclinedStep extends StatelessWidget {
  const _DeclinedStep({required this.controller, required this.onManualEntry});

  final InvoiceScanController controller;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RecordsEmptyState(
          key: const Key('invoice.declined'),
          icon: Icons.block_outlined,
          title: l10n.invoiceDeclinedTitle,
          body: l10n.invoiceDeclinedBody,
        ),
        const SizedBox(height: AppSpacing.xl),
        AppPrimaryButton(
          key: const Key('invoice.manualEntry'),
          label: l10n.invoiceEnterManually,
          icon: Icons.edit_outlined,
          onPressed: onManualEntry,
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          key: const Key('invoice.chooseAnother'),
          label: l10n.invoiceChooseAnother,
          onPressed: controller.restart,
        ),
      ],
    );
  }
}

/// Loading (NFR-02) and failures with retry and manual entry (INV-FR-10).
class _ProcessingStep extends StatelessWidget {
  const _ProcessingStep({
    required this.controller,
    required this.onManualEntry,
  });

  final InvoiceScanController controller;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dataFailure = controller.dataFailure;
    final aiFailure = controller.aiFailure;

    if (dataFailure == null && aiFailure == null) {
      final reading =
          controller.step == InvoiceScanStep.processing &&
          controller.stage == InvoiceProcessingStage.reading;
      final message = reading ? l10n.invoiceReading : l10n.invoiceUploading;
      return Padding(
        key: const Key('invoice.loading'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
            if (reading) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.invoiceReadingHint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      );
    }

    final String message;
    final bool canRetry;
    if (aiFailure != null) {
      message = l10n.invoiceReadFailed(l10n.aiFailureMessage(aiFailure));
      canRetry = AiException(aiFailure).isRetryable;
    } else if (controller.step == InvoiceScanStep.checkingConsent) {
      message = l10n.dataFailureMessage(dataFailure!);
      canRetry = true;
    } else {
      message = l10n.invoiceUploadFailed(l10n.dataFailureMessage(dataFailure!));
      canRetry = dataFailure != DataFailure.fileStorageUnavailable;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.error(key: const Key('invoice.error'), message: message),
        const SizedBox(height: AppSpacing.xl),
        if (canRetry) ...[
          AppPrimaryButton(
            key: const Key('invoice.retry'),
            label: l10n.commonRetry,
            icon: Icons.refresh,
            onPressed: controller.retry,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSecondaryButton(
          key: const Key('invoice.manualEntry'),
          label: l10n.invoiceEnterManually,
          icon: Icons.edit_outlined,
          onPressed: onManualEntry,
        ),
      ],
    );
  }
}

/// W12 – the values read from the invoice, editable; missing ones marked
/// with an icon and text, not by colour only (INV-FR-03/04, NFR-07).
/// Nothing is saved until "Confirm and save" (INV-FR-05).
class _ReviewForm extends StatefulWidget {
  const _ReviewForm({
    required this.controller,
    required this.services,
    required this.vehicleName,
    required this.onCancel,
  });

  final InvoiceScanController controller;
  final GarageServices services;
  final String vehicleName;
  final VoidCallback onCancel;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _formKey = GlobalKey<FormState>();
  late final InvoiceExtraction _read =
      widget.controller.extraction ?? InvoiceExtraction.empty;
  late final Set<InvoiceField> _missing = _read.missingFields;
  late MaintenanceEventType? _type = _read.type;
  late DateTime? _date = _read.date;
  late final _description = TextEditingController(text: _read.description);
  late final _cost = TextEditingController(
    text: _read.costAgorot == null
        ? null
        : Money.toInputText(_read.costAgorot!),
  );

  @override
  void dispose() {
    _description.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = widget.controller;
    if (controller.isSaving) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final details = MaintenanceValidators.buildDetails(
      type: _type!,
      date: _date!,
      odometer: '',
      description: _description.text,
      cost: _cost.text,
    );
    final saved = await controller.confirm(details);
    if (saved && mounted) {
      Navigator.of(context).pop(
        InvoiceScanSaved(
          vehicleId: controller.vehicleId,
          recordId: controller.invoiceId!,
          details: details,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = widget.controller;
    final saving = controller.isSaving;
    final file = controller.file;
    String? error(MaintenanceFieldError? e) =>
        e == null ? null : l10n.maintenanceFieldErrorMessage(e);

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.vehicleName, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.invoiceReviewIntro,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                MessageBanner.info(
                  key: const Key('invoice.aiNotice'),
                  message: _missing.isEmpty
                      ? l10n.invoiceAiNotice
                      : '${l10n.invoiceAiNotice} '
                            '${l10n.invoiceMissingCount(_missing.length)}',
                  icon: Icons.auto_awesome_outlined,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (file != null) ...[
                  Text(
                    l10n.invoicePreviewLabel,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AttachmentView(
                    key: const Key('invoice.preview'),
                    services: widget.services,
                    type: file.type,
                    bytes: file.bytes,
                    name: file.name,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                Text(
                  l10n.recordFormRequiredNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_missing.contains(InvoiceField.type))
                  const _NotReadNote(key: Key('invoice.notRead.type')),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: DropdownButtonFormField<MaintenanceEventType>(
                    key: const Key('invoice.type'),
                    initialValue: _type,
                    isExpanded: true,
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    validator: (v) => error(MaintenanceValidators.type(v)),
                    decoration: InputDecoration(
                      labelText: '${l10n.maintenanceTypeFieldLabel} *',
                    ),
                    onChanged: saving ? null : (v) => setState(() => _type = v),
                    items: [
                      for (final type in MaintenanceEventType.values)
                        DropdownMenuItem(
                          value: type,
                          child: Row(
                            children: [
                              Icon(maintenanceTypeIcon(type), size: 20),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  l10n.maintenanceTypeLabel(type),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (_missing.contains(InvoiceField.date))
                  const _NotReadNote(key: Key('invoice.notRead.date')),
                RecordDateField(
                  fieldKey: 'invoice.date',
                  label: '${l10n.recordDateLabel} *',
                  value: _date,
                  enabled: !saving,
                  lastDate: DateTime.now(),
                  validator: (v) => error(MaintenanceValidators.date(v)),
                  onChanged: (d) => setState(() => _date = d),
                ),
                if (_missing.contains(InvoiceField.cost))
                  const _NotReadNote(key: Key('invoice.notRead.cost')),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: TextFormField(
                    key: const Key('invoice.cost'),
                    controller: _cost,
                    enabled: !saving,
                    textDirection: TextDirection.ltr,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
                      LengthLimitingTextInputFormatter(12),
                    ],
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    validator: (v) => error(MaintenanceValidators.cost(v)),
                    decoration: InputDecoration(
                      labelText: l10n.recordCostLabel,
                      prefixText: '₪ ',
                    ),
                  ),
                ),
                if (_missing.contains(InvoiceField.description))
                  const _NotReadNote(key: Key('invoice.notRead.description')),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: TextFormField(
                    key: const Key('invoice.description'),
                    controller: _description,
                    enabled: !saving,
                    minLines: 2,
                    maxLines: 5,
                    buildCounter: storedLengthCounter(
                      _description,
                      MaintenanceValidators.descriptionMaxLength,
                    ),
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (v) =>
                        error(MaintenanceValidators.description(v)),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.maintenanceDescriptionLabel,
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                if (controller.saveFailure != null) ...[
                  MessageBanner.error(
                    key: const Key('invoice.saveError'),
                    message: l10n.recordSaveFailed(
                      l10n.dataFailureMessage(controller.saveFailure!),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                AppPrimaryButton(
                  key: const Key('invoice.confirmSave'),
                  label: l10n.invoiceConfirmSave,
                  icon: Icons.check,
                  isLoading: saving,
                  loadingSemanticsLabel: l10n.recordSaving,
                  onPressed: _save,
                ),
                const SizedBox(height: AppSpacing.md),
                AppSecondaryButton(
                  key: const Key('invoice.cancel'),
                  label: l10n.invoiceCancelReview,
                  onPressed: saving ? null : widget.onCancel,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks a field the AI could not read: icon and text, so it is never
/// shown by colour alone (INV-FR-04, NFR-07).
class _NotReadNote extends StatelessWidget {
  const _NotReadNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.edit_note, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              l10n.invoiceFieldNotRead,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: AppFontWeights.strong,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

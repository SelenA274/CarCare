import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../vehicles/application/garage_services.dart';
import '../application/maintenance_form_controller.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_validators.dart';
import 'maintenance_messages.dart';
import 'widgets/attachment_view.dart';

/// What the form returns after the server confirmed a save.
class MaintenanceSaveResult {
  const MaintenanceSaveResult({
    required this.recordId,
    required this.details,
    required this.isNew,
  });

  final String recordId;
  final MaintenanceDetails details;
  final bool isNew;
}

/// SCR-06 record form – add or edit a maintenance record (MNT-FR-01 … 06).
///
/// Event type and date are required and marked in advance; errors appear
/// next to the field. The screen closes only after the server confirmed
/// the save; a failed save keeps every value for retry (MNT-FR-10).
class MaintenanceFormScreen extends StatefulWidget {
  const MaintenanceFormScreen({
    super.key,
    required this.services,
    required this.ownerId,
    required this.vehicleId,
    required this.vehicleName,
    this.record,
    this.initialType,
    this.title,
    this.note,
    this.saveNew,
  });

  final GarageServices services;
  final String ownerId;
  final String vehicleId;
  final String vehicleName;

  /// The record to edit, or `null` to add one.
  final MaintenanceRecord? record;

  /// Preselected event type of a new record.
  final MaintenanceEventType? initialType;

  /// Title and explanation instead of the defaults (completing a
  /// reminder, REM-FR-05).
  final String? title;
  final String? note;

  /// Saves a new record in place of the maintenance repository.
  final MaintenanceSaveAction? saveNew;

  static Route<MaintenanceSaveResult> route({
    required GarageServices services,
    required String ownerId,
    required String vehicleId,
    required String vehicleName,
    MaintenanceRecord? record,
    MaintenanceEventType? initialType,
    String? title,
    String? note,
    MaintenanceSaveAction? saveNew,
  }) => MaterialPageRoute<MaintenanceSaveResult>(
    builder: (_) => MaintenanceFormScreen(
      services: services,
      ownerId: ownerId,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      record: record,
      initialType: initialType,
      title: title,
      note: note,
      saveNew: saveNew,
    ),
  );

  @override
  State<MaintenanceFormScreen> createState() => _MaintenanceFormScreenState();
}

class _MaintenanceFormScreenState extends State<MaintenanceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final MaintenanceFormController _controller = MaintenanceFormController(
    repository: widget.services.maintenance,
    fileStore: widget.services.fileStore,
    picker: widget.services.picker,
    ownerId: widget.ownerId,
    vehicleId: widget.vehicleId,
    existing: widget.record,
    saveNew: widget.saveNew,
  );

  late final MaintenanceDetails? _initial = widget.record?.details;
  late MaintenanceEventType? _type = _initial?.type ?? widget.initialType;
  late DateTime? _date = _initial?.date ?? CalendarDate.today();
  late final _odometer = TextEditingController(
    text: _initial?.odometerKm?.toString(),
  );
  late final _description = TextEditingController(text: _initial?.description);
  late final _cost = TextEditingController(
    text: _initial?.costAgorot == null
        ? null
        : Money.toInputText(_initial!.costAgorot!),
  );

  @override
  void dispose() {
    _controller.dispose();
    _odometer.dispose();
    _description.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_controller.isSaving) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final details = MaintenanceValidators.buildDetails(
      type: _type!,
      date: _date!,
      odometer: _odometer.text,
      description: _description.text,
      cost: _cost.text,
    );
    final saved = await _controller.save(details);
    if (saved && mounted) {
      Navigator.of(context).pop(
        MaintenanceSaveResult(
          recordId: _controller.recordId,
          details: details,
          isNew: !_controller.isEditing,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final saving = _controller.isSaving;
        return PopScope(
          canPop: !saving,
          child: Scaffold(
            appBar: AppBar(
              title: Semantics(
                header: true,
                child: Text(
                  widget.title ??
                      (_controller.isEditing
                          ? l10n.maintenanceFormEditTitle
                          : l10n.maintenanceFormAddTitle),
                ),
              ),
            ),
            body: SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: [
                    ContentWidth(child: _fields(context, l10n, saving)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fields(BuildContext context, AppLocalizations l10n, bool saving) {
    final theme = Theme.of(context);
    String? error(MaintenanceFieldError? e) =>
        e == null ? null : l10n.maintenanceFieldErrorMessage(e);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.vehicleName, style: theme.textTheme.titleMedium),
        if (widget.note != null) ...[
          const SizedBox(height: AppSpacing.sm),
          MessageBanner.info(
            key: const Key('maintenanceForm.note'),
            message: widget.note!,
            icon: Icons.task_alt,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.recordFormRequiredNote,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: DropdownButtonFormField<MaintenanceEventType>(
            key: const Key('maintenanceForm.type'),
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
        RecordDateField(
          fieldKey: 'maintenanceForm.date',
          label: '${l10n.recordDateLabel} *',
          value: _date,
          enabled: !saving,
          lastDate: DateTime.now(),
          validator: (v) => error(MaintenanceValidators.date(v)),
          onChanged: (d) => setState(() => _date = d),
        ),
        _NumberField(
          fieldKey: const Key('maintenanceForm.odometer'),
          controller: _odometer,
          label: l10n.recordOdometerLabel,
          enabled: !saving,
          digitsOnly: true,
          maxLength: MaintenanceValidators.odometerMaxLength,
          validator: (v) => error(MaintenanceValidators.odometer(v)),
        ),
        _NumberField(
          fieldKey: const Key('maintenanceForm.cost'),
          controller: _cost,
          label: l10n.recordCostLabel,
          enabled: !saving,
          prefix: '\u20AA ',
          validator: (v) => error(MaintenanceValidators.cost(v)),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: TextFormField(
            key: const Key('maintenanceForm.description'),
            controller: _description,
            enabled: !saving,
            minLines: 2,
            maxLines: 5,
            // Counted as the server counts it (emoji count 2 or more), with
            // an error while typing instead of a silent cut-off.
            buildCounter: storedLengthCounter(
              _description,
              MaintenanceValidators.descriptionMaxLength,
            ),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (v) {
              final error = MaintenanceValidators.description(v);
              return error == null
                  ? null
                  : l10n.maintenanceFieldErrorMessage(error);
            },
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.maintenanceDescriptionLabel,
              alignLabelWithHint: true,
            ),
          ),
        ),
        _AttachmentSection(controller: _controller, services: widget.services),
        const SizedBox(height: AppSpacing.xl),
        if (_controller.saveFailure != null) ...[
          MessageBanner.error(
            key: const Key('maintenanceForm.error'),
            message: _controller.uploadFailed
                ? l10n.maintenanceAttachmentUploadFailed(
                    l10n.dataFailureMessage(_controller.saveFailure!),
                  )
                : l10n.recordSaveFailed(
                    l10n.dataFailureMessage(_controller.saveFailure!),
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppPrimaryButton(
          key: const Key('maintenanceForm.save'),
          label: l10n.recordSave,
          icon: Icons.check,
          isLoading: saving,
          loadingSemanticsLabel: l10n.recordSaving,
          onPressed: _save,
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          key: const Key('maintenanceForm.cancel'),
          label: l10n.commonCancel,
          onPressed: saving ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// A number input written left-to-right, with an error under the field.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.enabled,
    required this.validator,
    this.digitsOnly = false,
    this.maxLength,
    this.prefix,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final bool digitsOnly;
  final int? maxLength;
  final String? prefix;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: TextFormField(
      key: fieldKey,
      controller: controller,
      enabled: enabled,
      textDirection: TextDirection.ltr,
      keyboardType: digitsOnly
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [
        if (digitsOnly)
          FilteringTextInputFormatter.digitsOnly
        else
          FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
        LengthLimitingTextInputFormatter(maxLength ?? 12),
      ],
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: validator,
      decoration: InputDecoration(labelText: label, prefixText: prefix),
    ),
  );
}

/// The one optional attachment: photo, gallery or a file (JPG, PNG, PDF up
/// to 10 MB). Shown as "will be uploaded" until saved; an upload failure is
/// reported and the record is not saved (MNT-FR-05).
class _AttachmentSection extends StatelessWidget {
  const _AttachmentSection({required this.controller, required this.services});

  final MaintenanceFormController controller;
  final GarageServices services;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final picked = controller.pickedAttachment;
    final saved = controller.savedAttachment;
    final busy = controller.isSaving || controller.isPicking;
    final hasFile = picked != null || saved != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.maintenanceAttachmentLabel,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (!controller.canAttach)
          MessageBanner.info(
            key: const Key('maintenanceForm.attachmentUnavailable'),
            message: l10n.maintenanceAttachmentUnavailable,
            icon: Icons.info_outline,
          )
        else ...[
          if (picked != null) ...[
            AttachmentView(
              key: const Key('maintenanceForm.pickedAttachment'),
              services: services,
              type: picked.type,
              bytes: picked.bytes,
              name: picked.name,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.maintenanceAttachmentPending,
              key: const Key('maintenanceForm.attachmentPending'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else if (saved != null)
            AttachmentView(
              key: const Key('maintenanceForm.savedAttachment'),
              services: services,
              type: saved.type,
              path: saved.path,
              name: saved.name,
              sizeBytes: saved.sizeBytes,
            ),
          if (controller.attachmentChoice == AttachmentChoice.remove)
            Text(
              l10n.maintenanceAttachmentWillBeRemoved,
              key: const Key('maintenanceForm.attachmentRemoved'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (hasFile)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('maintenanceForm.removeAttachment'),
                onPressed: busy ? null : controller.removeAttachment,
                icon: const Icon(Icons.close),
                label: Text(l10n.maintenanceAttachmentRemove),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          if (controller.isPicking)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (controller.supportsCamera) ...[
            AppSecondaryButton(
              key: const Key('maintenanceForm.takePhoto'),
              label: l10n.vehicleImageTakePhoto,
              icon: Icons.photo_camera_outlined,
              onPressed: busy
                  ? null
                  : () => controller.pick(AttachmentSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppSecondaryButton(
            key: const Key('maintenanceForm.chooseImage'),
            label: l10n.vehicleImageChooseFromGallery,
            icon: Icons.photo_library_outlined,
            onPressed: busy
                ? null
                : () => controller.pick(AttachmentSource.gallery),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('maintenanceForm.chooseFile'),
            label: l10n.maintenanceAttachmentChooseFile,
            icon: Icons.attach_file,
            onPressed: busy
                ? null
                : () => controller.pick(AttachmentSource.files),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.maintenanceAttachmentHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (controller.attachmentFailure != null) ...[
            const SizedBox(height: AppSpacing.md),
            MessageBanner.error(
              key: const Key('maintenanceForm.attachmentError'),
              message: l10n.dataFailureMessage(controller.attachmentFailure!),
            ),
          ],
        ],
      ],
    );
  }
}

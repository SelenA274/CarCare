import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/files/attachment_picker.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../reminders/presentation/reminder_flows.dart';
import '../application/garage_services.dart';
import '../application/vehicle_form_controller.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_validators.dart';
import 'vehicle_messages.dart';
import 'widgets/vehicle_image.dart';

/// SCR-04 – Add or edit a vehicle (GAR-FR-01, GAR-FR-02, GAR-FR-06,
/// GAR-FR-07, GAR-FR-11).
///
/// Make, model, year and vehicle type are required and marked in advance;
/// errors appear next to the field. The type decides whether the powertrain
/// (both hybrid types, required) or the battery capacity (electric,
/// optional) is asked for (GAR-FR-13). The screen closes only after the server confirmed the
/// save, and returns the vehicle id. A failed save keeps every value in the
/// form for retry (GAR-AC-10).
class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({
    super.key,
    required this.services,
    required this.ownerId,
    this.vehicle,
  });

  final GarageServices services;
  final String ownerId;

  /// The vehicle to edit, or `null` to add one.
  final Vehicle? vehicle;

  /// Opens SCR-04. Completes with the saved vehicle's id, or `null` when
  /// the user left without saving.
  static Route<String> route({
    required GarageServices services,
    required String ownerId,
    Vehicle? vehicle,
  }) => MaterialPageRoute<String>(
    builder: (_) => VehicleFormScreen(
      services: services,
      ownerId: ownerId,
      vehicle: vehicle,
    ),
  );

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final VehicleFormController _controller = VehicleFormController(
    repository: widget.services.repository,
    fileStore: widget.services.fileStore,
    picker: widget.services.picker,
    ownerId: widget.ownerId,
    existing: widget.vehicle,
  );

  late final VehicleDetails? _initial = widget.vehicle?.details;
  late final _make = TextEditingController(text: _initial?.make);
  late final _model = TextEditingController(text: _initial?.model);
  late final _year = TextEditingController(text: _initial?.year.toString());
  late final _plate = TextEditingController(text: _initial?.licensePlate);
  late final _odometer = TextEditingController(
    text: _initial?.odometerKm?.toString(),
  );
  late final _battery = TextEditingController(
    text: switch (_initial?.batteryCapacityKwh) {
      null => null,
      final kwh => VehicleValidators.batteryInputText(kwh),
    },
  );

  // Kept while the form is open even when the chosen type hides the field,
  // so choosing a type by mistake loses nothing. Saving drops hidden values.
  late VehicleType? _type = _initial?.vehicleType;
  late Powertrain? _powertrain = _initial?.powertrain;
  late DateTime? _insuranceExpiry = _initial?.insuranceExpiry;
  late DateTime? _licenseExpiry = _initial?.licenseExpiry;

  @override
  void dispose() {
    _controller.dispose();
    for (final c in [_make, _model, _year, _plate, _odometer, _battery]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_controller.isSaving) return;
    FocusScope.of(context).unfocus();
    final type = _type;
    if (!(_formKey.currentState?.validate() ?? false) || type == null) return;

    final details = VehicleValidators.buildDetails(
      make: _make.text,
      model: _model.text,
      year: _year.text,
      licensePlate: _plate.text,
      odometer: _odometer.text,
      vehicleType: type,
      powertrain: _powertrain,
      batteryCapacity: _battery.text,
      insuranceExpiry: _insuranceExpiry,
      licenseExpiry: _licenseExpiry,
    );
    final saved = await _controller.save(details);
    if (!saved || !mounted) return;
    // Its insurance and licence dates now have reminders (REM-FR-01): the
    // right moment to ask for notifications (D6).
    if (details.insuranceExpiry != null || details.licenseExpiry != null) {
      await askForNotificationsInContext(
        context,
        widget.services,
        reportDenied: false,
      );
      if (!mounted) return;
    }
    Navigator.of(context).pop(_controller.vehicleId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final saving = _controller.isSaving;
        return PopScope(
          // Leaving while the server has not answered could hide the result.
          canPop: !saving,
          child: Scaffold(
            appBar: AppBar(
              title: Semantics(
                header: true,
                child: Text(
                  _controller.isEditing
                      ? l10n.vehicleFormEditTitle
                      : l10n.vehicleFormAddTitle,
                ),
              ),
            ),
            body: SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppSpacing.maxContentWidth,
                        ),
                        child: _fields(context, l10n, saving),
                      ),
                    ),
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
    String? fieldError(VehicleFieldError? error) =>
        error == null ? null : l10n.vehicleFieldErrorMessage(error);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.vehicleFormRequiredNote,
          key: const Key('vehicleForm.requiredNote'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _TextField(
          fieldKey: const Key('vehicleForm.make'),
          controller: _make,
          label: '${l10n.vehicleMakeLabel} *',
          enabled: !saving,
          maxLength: VehicleValidators.makeMaxLength,
          capitalization: TextCapitalization.words,
          validator: (v) => fieldError(VehicleValidators.make(v)),
        ),
        _TextField(
          fieldKey: const Key('vehicleForm.model'),
          controller: _model,
          label: '${l10n.vehicleModelLabel} *',
          enabled: !saving,
          maxLength: VehicleValidators.modelMaxLength,
          capitalization: TextCapitalization.words,
          validator: (v) => fieldError(VehicleValidators.model(v)),
        ),
        _TextField(
          fieldKey: const Key('vehicleForm.year'),
          controller: _year,
          label: '${l10n.vehicleYearLabel} *',
          enabled: !saving,
          keyboardType: TextInputType.number,
          ltr: true,
          formatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(VehicleValidators.yearLength),
          ],
          validator: (v) => fieldError(VehicleValidators.year(v)),
        ),
        _ChoiceField<VehicleType>(
          fieldKey: const Key('vehicleForm.type'),
          label: '${l10n.vehicleTypeLabel} *',
          value: _type,
          values: VehicleType.values,
          nameOf: l10n.vehicleTypeName,
          enabled: !saving,
          validator: (v) => fieldError(VehicleValidators.vehicleType(v)),
          onChanged: (v) => setState(() => _type = v),
        ),
        if (_type?.needsPowertrain ?? false)
          _ChoiceField<Powertrain>(
            fieldKey: const Key('vehicleForm.powertrain'),
            label: '${l10n.vehiclePowertrainLabel} *',
            value: _powertrain,
            values: Powertrain.values,
            nameOf: l10n.powertrainName,
            enabled: !saving,
            validator: (v) =>
                fieldError(VehicleValidators.powertrain(_type, v)),
            onChanged: (v) => setState(() => _powertrain = v),
          ),
        if (_type?.hasBatteryCapacity ?? false)
          _TextField(
            fieldKey: const Key('vehicleForm.battery'),
            controller: _battery,
            label: l10n.vehicleBatteryLabel,
            enabled: !saving,
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            ltr: true,
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
              LengthLimitingTextInputFormatter(
                VehicleValidators.batteryMaxLength,
              ),
            ],
            validator: (v) => fieldError(VehicleValidators.batteryCapacity(v)),
          ),
        _TextField(
          fieldKey: const Key('vehicleForm.plate'),
          controller: _plate,
          label: l10n.vehicleLicensePlateLabel,
          enabled: !saving,
          maxLength: VehicleValidators.licensePlateMaxLength,
          capitalization: TextCapitalization.characters,
          ltr: true,
        ),
        _TextField(
          fieldKey: const Key('vehicleForm.odometer'),
          controller: _odometer,
          label: l10n.vehicleOdometerLabel,
          enabled: !saving,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          ltr: true,
          formatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
            LengthLimitingTextInputFormatter(
              VehicleValidators.odometerMaxLength,
            ),
          ],
          validator: (v) => fieldError(VehicleValidators.odometer(v)),
        ),
        _DateField(
          keyName: 'vehicleForm.insuranceExpiry',
          label: l10n.vehicleInsuranceExpiryLabel,
          value: _insuranceExpiry,
          enabled: !saving,
          onChanged: (d) => setState(() => _insuranceExpiry = d),
        ),
        _DateField(
          keyName: 'vehicleForm.licenseExpiry',
          label: l10n.vehicleLicenseExpiryLabel,
          value: _licenseExpiry,
          enabled: !saving,
          onChanged: (d) => setState(() => _licenseExpiry = d),
        ),
        _ImageSection(
          controller: _controller,
          loader: widget.services.images,
          vehicleName: widget.vehicle?.displayName ?? l10n.vehicleFormAddTitle,
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_controller.saveFailure != null) ...[
          MessageBanner.error(
            key: const Key('vehicleForm.error'),
            message: _controller.imageUploadFailed
                ? l10n.vehicleImageUploadFailed(
                    l10n.dataFailureMessage(_controller.saveFailure!),
                  )
                : l10n.vehicleSaveFailed(
                    l10n.dataFailureMessage(_controller.saveFailure!),
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppPrimaryButton(
          key: const Key('vehicleForm.save'),
          label: l10n.vehicleFormSave,
          icon: Icons.check,
          isLoading: saving,
          loadingSemanticsLabel: l10n.vehicleFormSaving,
          onPressed: _save,
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          key: const Key('vehicleForm.cancel'),
          label: l10n.commonCancel,
          onPressed: saving ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.enabled,
    this.validator,
    this.keyboardType,
    this.formatters,
    this.maxLength,
    this.capitalization = TextCapitalization.none,
    this.ltr = false,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final int? maxLength;
  final TextCapitalization capitalization;

  /// Numbers and plates are always written left-to-right.
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: TextFormField(
        key: fieldKey,
        controller: controller,
        enabled: enabled,
        keyboardType: keyboardType,
        textCapitalization: capitalization,
        textDirection: ltr ? TextDirection.ltr : null,
        textInputAction: TextInputAction.next,
        inputFormatters: [
          ...?formatters,
          if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
        ],
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        validator: validator,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

/// One choice from a fixed list. Nothing is chosen in advance, and there is
/// no "not specified" item.
class _ChoiceField<T> extends StatelessWidget {
  const _ChoiceField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.values,
    required this.nameOf,
    required this.enabled,
    required this.validator,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final T? value;
  final List<T> values;
  final String Function(T) nameOf;
  final bool enabled;
  final FormFieldValidator<T> validator;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: DropdownButtonFormField<T>(
      key: fieldKey,
      initialValue: value,
      isExpanded: true,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      decoration: InputDecoration(labelText: label),
      validator: validator,
      onChanged: enabled ? onChanged : null,
      items: [
        for (final v in values)
          DropdownMenuItem<T>(value: v, child: Text(nameOf(v))),
      ],
    ),
  );
}

/// An optional calendar date with a picker and a clear button.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.keyName,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  /// Test key of the field; the clear button uses `<keyName>.clear`.
  final String keyName;
  final String label;
  final DateTime? value;
  final bool enabled;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    // Otherwise the text field focused before the picker gets focus back
    // when it closes and the keyboard reopens over the form (QA UX-01).
    FocusManager.instance.primaryFocus?.unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 30),
      helpText: label,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Semantics(
        button: true,
        label: label,
        value: date == null
            ? l10n.vehicleNotSpecified
            : l10n.formatVehicleDate(date),
        excludeSemantics: true,
        onTap: enabled ? () => _pick(context) : null,
        child: InkWell(
          key: Key(keyName),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.input)),
          onTap: enabled ? () => _pick(context) : null,
          child: InputDecorator(
            isEmpty: false,
            decoration: InputDecoration(
              labelText: label,
              enabled: enabled,
              prefixIcon: const Icon(Icons.event_outlined),
              suffixIcon: date == null || !enabled
                  ? null
                  : IconButton(
                      key: Key('$keyName.clear'),
                      tooltip: l10n.vehicleDateClear,
                      icon: const Icon(Icons.clear),
                      onPressed: () => onChanged(null),
                    ),
            ),
            child: Text(
              date == null
                  ? l10n.vehicleNotSpecified
                  : l10n.formatVehicleDate(date),
            ),
          ),
        ),
      ),
    );
  }
}

/// Optional photo (GAR-FR-07): camera or gallery, with a gallery fallback
/// when there is no camera, and the option to continue without a photo.
class _ImageSection extends StatelessWidget {
  const _ImageSection({
    required this.controller,
    required this.loader,
    required this.vehicleName,
  });

  final VehicleFormController controller;
  final VehicleImageLoader loader;
  final String vehicleName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final picked = controller.pickedImage;
    final saved = controller.savedImagePath;
    final busy = controller.isSaving || controller.isPickingImage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.vehicleImageLabel, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (!controller.canAddImage)
          MessageBanner.info(
            key: const Key('vehicleForm.imageUnavailable'),
            message: l10n.vehicleImageUnavailable,
            icon: Icons.info_outline,
          )
        else ...[
          if (picked != null || saved != null) ...[
            VehicleImage(
              loader: loader,
              imagePath: saved,
              bytes: picked?.bytes,
              height: 180,
              semanticsLabel: l10n.vehicleImageSemantics(vehicleName),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (picked != null) ...[
            Text(
              l10n.vehicleImagePending,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              key: const Key('vehicleForm.removePhoto'),
              onPressed: busy ? null : controller.removePickedImage,
              icon: const Icon(Icons.close),
              label: Text(l10n.vehicleImageRemoveSelected),
            ),
          ],
          if (controller.supportsCamera) ...[
            AppSecondaryButton(
              key: const Key('vehicleForm.takePhoto'),
              label: l10n.vehicleImageTakePhoto,
              icon: Icons.photo_camera_outlined,
              onPressed: busy
                  ? null
                  : () => controller.pickImage(ImageSourceOption.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppSecondaryButton(
            key: const Key('vehicleForm.chooseFromGallery'),
            label: l10n.vehicleImageChooseFromGallery,
            icon: Icons.photo_library_outlined,
            onPressed: busy
                ? null
                : () => controller.pickImage(ImageSourceOption.gallery),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.vehicleImageHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (controller.imageFailure != null) ...[
            const SizedBox(height: AppSpacing.md),
            MessageBanner.error(
              key: const Key('vehicleForm.imageError'),
              message: l10n.dataFailureMessage(controller.imageFailure!),
            ),
          ],
        ],
      ],
    );
  }
}

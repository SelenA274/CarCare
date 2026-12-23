import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../fuel/domain/charging_validators.dart';
import '../../fuel/domain/home_tariff.dart';
import '../domain/user_settings_repository.dart';

/// The tariff the user saved, or `tariff: null` when it was removed.
typedef HomeTariffChange = ({int? tariff});

/// Sets, changes or removes the home electricity tariff (W-13,
/// FUEL-FR-15). Completes with the change once the server confirmed it, or
/// with `null` when the user cancelled.
Future<HomeTariffChange?> showHomeTariffDialog(
  BuildContext context, {
  required UserSettingsRepository settings,
  required String ownerId,
  required int? current,
}) => showDialog<HomeTariffChange>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      _HomeTariffDialog(settings: settings, ownerId: ownerId, current: current),
);

class _HomeTariffDialog extends StatefulWidget {
  const _HomeTariffDialog({
    required this.settings,
    required this.ownerId,
    required this.current,
  });

  final UserSettingsRepository settings;
  final String ownerId;
  final int? current;

  @override
  State<_HomeTariffDialog> createState() => _HomeTariffDialogState();
}

class _HomeTariffDialogState extends State<_HomeTariffDialog> {
  final _formKey = GlobalKey<FormState>();
  final _saving = ActionRunner();
  late final _price = TextEditingController(
    text: widget.current == null
        ? null
        : HomeTariff.toInputText(widget.current!),
  );

  @override
  void dispose() {
    _saving.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _store(int? tariff) async {
    final saved = await _saving.run(
      () => widget.settings.saveHomeTariff(widget.ownerId, tariff),
    );
    if (saved && mounted) Navigator.of(context).pop((tariff: tariff));
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    _store(HomeTariff.parse(_price.text).value);
  }

  static String _message(AppLocalizations l10n, TariffFieldError error) =>
      switch (error) {
        TariffFieldError.required => l10n.homeTariffRequired,
        TariffFieldError.invalid => l10n.homeTariffInvalid,
        TariffFieldError.tooManyDecimals => l10n.homeTariffTooManyDecimals,
        TariffFieldError.notPositive => l10n.homeTariffNotPositive,
        TariffFieldError.tooLarge => l10n.homeTariffTooLarge,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _saving,
      builder: (context, _) {
        final busy = _saving.isBusy;
        final failure = _saving.failure;
        return PopScope(
          canPop: !busy,
          child: AlertDialog(
            key: const Key('homeTariff.dialog'),
            // The title scrolls too: small screens with large text or an
            // open keyboard have little room.
            scrollable: true,
            icon: const Icon(Icons.bolt_outlined),
            title: Text(l10n.homeTariffLabel),
            content: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Room for the field's floating label.
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    key: const Key('homeTariff.price'),
                    controller: _price,
                    autofocus: true,
                    enabled: !busy,
                    textDirection: TextDirection.ltr,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
                      LengthLimitingTextInputFormatter(10),
                    ],
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    validator: (v) {
                      final error = ChargingValidators.tariff(v);
                      return error == null ? null : _message(l10n, error);
                    },
                    decoration: InputDecoration(
                      labelText: l10n.homeTariffFieldLabel,
                      helperText: l10n.homeTariffHint,
                      helperMaxLines: 6,
                      errorMaxLines: 4,
                    ),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    MessageBanner.error(
                      key: const Key('homeTariff.error'),
                      message: l10n.homeTariffSaveFailed(
                        l10n.dataFailureMessage(failure),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (widget.current != null)
                TextButton(
                  key: const Key('homeTariff.remove'),
                  onPressed: busy ? null : () => _store(null),
                  child: Text(l10n.homeTariffRemove),
                ),
              TextButton(
                key: const Key('homeTariff.cancel'),
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: const Key('homeTariff.save'),
                onPressed: busy ? null : _save,
                child: busy
                    ? SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: l10n.recordSaving,
                        ),
                      )
                    : Text(l10n.recordSave),
              ),
            ],
          ),
        );
      },
    );
  }
}

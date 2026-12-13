import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// Email input shared by SCR-01 and the password-reset dialog.
class EmailField extends StatelessWidget {
  const EmailField({
    super.key,
    required this.controller,
    required this.validator,
    this.onChanged,
    this.serverErrorText,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final ValueChanged<String>? onChanged;

  /// Error returned by the server for this field, shown next to it (NFR-10).
  final String? serverErrorText;
  final bool enabled;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      enableSuggestions: false,
      // Email addresses are always written left-to-right, also in Hebrew UI.
      textDirection: TextDirection.ltr,
      textInputAction: textInputAction,
      autofillHints: const [AutofillHints.email],
      validator: validator,
      // No validation while the user first types; once a submit has shown
      // an error, the field re-validates on every change, so the message
      // updates or disappears as soon as the input is fixed.
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      forceErrorText: serverErrorText,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
      decoration: InputDecoration(
        labelText: l10n.authEmailLabel,
        prefixIcon: const Icon(Icons.mail_outline),
      ),
    );
  }
}

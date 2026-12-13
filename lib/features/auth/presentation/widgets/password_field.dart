import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// Password input with a show/hide toggle (W-01).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.isRegistration,
    required this.validator,
    required this.onChanged,
    required this.onSubmitted,
    this.serverErrorText,
    this.enabled = true,
  });

  final TextEditingController controller;
  final bool isRegistration;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  /// Error returned by the server for this field, shown next to it (NFR-10).
  final String? serverErrorText;
  final bool enabled;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      key: const Key('auth.password'),
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _obscured,
      enableSuggestions: false,
      autocorrect: false,
      // Passwords are typed left-to-right in both languages.
      textDirection: TextDirection.ltr,
      textInputAction: TextInputAction.done,
      autofillHints: [
        widget.isRegistration
            ? AutofillHints.newPassword
            : AutofillHints.password,
      ],
      validator: widget.validator,
      // See EmailField: re-validates while typing only after an error.
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      forceErrorText: widget.serverErrorText,
      onChanged: widget.onChanged,
      onFieldSubmitted: (_) => widget.onSubmitted(),
      decoration: InputDecoration(
        labelText: l10n.authPasswordLabel,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          key: const Key('auth.password.toggle'),
          tooltip: _obscured ? l10n.authShowPassword : l10n.authHidePassword,
          icon: Icon(
            _obscured
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      ),
    );
  }
}

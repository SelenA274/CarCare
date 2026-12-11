import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/message_banner.dart';
import '../application/password_reset_controller.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_messages.dart';
import 'widgets/email_field.dart';

/// Password-reset flow opened from SCR-01 (PRD FR-003, US-01 AC-4).
///
/// After sending, a neutral confirmation is shown that does not reveal
/// whether an account exists. Expired or invalid links are handled by
/// Firebase's hosted action page; the user requests a new link from here
/// (decision D4, US-01 AC-5).
class ForgotPasswordDialog extends StatefulWidget {
  const ForgotPasswordDialog({
    super.key,
    required this.repository,
    this.initialEmail = '',
  });

  final AuthRepository repository;
  final String initialEmail;

  static Future<void> show(
    BuildContext context, {
    required AuthRepository repository,
    String initialEmail = '',
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ForgotPasswordDialog(
        repository: repository,
        initialEmail: initialEmail,
      ),
    );
  }

  @override
  State<ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<ForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  late final PasswordResetController _controller = PasswordResetController(
    widget.repository,
  );

  @override
  void dispose() {
    _email.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _controller.send(
      email: _email.text,
      languageCode: Localizations.localeOf(context).languageCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isSending = _controller.status == PasswordResetStatus.sending;
        final isSent = _controller.status == PasswordResetStatus.sent;
        final failure = _controller.failure;

        return AlertDialog(
          title: Text(l10n.resetTitle),
          content: SingleChildScrollView(
            child: isSent
                ? MessageBanner.info(
                    key: const Key('reset.confirmation'),
                    message: l10n.resetConfirmation,
                    icon: Icons.mark_email_read_outlined,
                  )
                : Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.resetDescription),
                        const SizedBox(height: 16),
                        EmailField(
                          key: const Key('reset.email'),
                          controller: _email,
                          enabled: !isSending,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          validator: (value) {
                            final error = AuthValidators.email(value);
                            return error == null
                                ? null
                                : l10n.authFieldErrorMessage(error);
                          },
                        ),
                        if (failure != null) ...[
                          const SizedBox(height: 12),
                          MessageBanner.error(
                            message: l10n.authFailureMessage(failure),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
          actions: isSent
              ? [
                  TextButton(
                    key: const Key('reset.close'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.resetCloseButton),
                  ),
                ]
              : [
                  TextButton(
                    onPressed: isSending
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.resetCancelButton),
                  ),
                  FilledButton(
                    key: const Key('reset.send'),
                    onPressed: isSending ? null : _send,
                    child: isSending
                        ? SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: l10n.authSubmitting,
                            ),
                          )
                        : Text(l10n.resetSendButton),
                  ),
                ],
        );
      },
    );
  }
}

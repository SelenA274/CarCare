import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../application/password_reset_controller.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_messages.dart';
import 'widgets/auth_split_layout.dart';
import 'widgets/email_field.dart';

/// Password-reset flow opened from SCR-01 (PRD FR-003, US-01 AC-4).
///
/// After sending, a neutral confirmation is shown that does not reveal
/// whether an account exists. Expired or invalid links are handled by
/// Firebase's hosted action page; the user requests a new link from here
/// (decision D4, US-01 AC-5). Behaviour is unchanged from Phase 1; only the
/// presentation moved from a dialog to a screen (Design System V1).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.repository,
    this.initialEmail = '',
  });

  final AuthRepository repository;
  final String initialEmail;

  static Route<void> route({
    required AuthRepository repository,
    String initialEmail = '',
  }) => MaterialPageRoute<void>(
    builder: (_) => ForgotPasswordScreen(
      repository: repository,
      initialEmail: initialEmail,
    ),
  );

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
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
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _controller.send(
      email: _email.text,
      languageCode: Localizations.localeOf(context).languageCode,
    );
  }

  void _backToSignIn() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColorTokens.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isSending = _controller.status == PasswordResetStatus.sending;
        final isSent = _controller.status == PasswordResetStatus.sent;
        final failure = _controller.failure;

        return AuthSplitLayout(
          // After sending, the header describes the next step instead of
          // repeating the "enter your email" instructions.
          title: isSent ? l10n.resetSentTitle : l10n.resetTitle,
          subtitle: isSent ? l10n.resetSentDescription : l10n.resetDescription,
          leading: BackButton(
            key: const Key('reset.back'),
            color: tokens.heroForeground,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isSent) ...[
                  MessageBanner.success(
                    key: const Key('reset.confirmation'),
                    message: l10n.resetConfirmation,
                    icon: Icons.mark_email_read_outlined,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppPrimaryButton(
                    key: const Key('reset.backToSignIn'),
                    label: l10n.resetBackToSignIn,
                    onPressed: _backToSignIn,
                  ),
                ] else ...[
                  EmailField(
                    key: const Key('reset.email'),
                    controller: _email,
                    enabled: !isSending,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    onChanged: (_) => _controller.clearFailure(),
                    validator: (value) {
                      final error = AuthValidators.email(value);
                      return error == null
                          ? null
                          : l10n.authFieldErrorMessage(error);
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (failure != null) ...[
                    MessageBanner.error(
                      key: const Key('reset.error'),
                      message: l10n.authFailureMessage(failure),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  AppPrimaryButton(
                    key: const Key('reset.send'),
                    label: l10n.resetSendButton,
                    isLoading: isSending,
                    loadingSemanticsLabel: l10n.authSubmitting,
                    onPressed: _send,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppSecondaryButton(
                    key: const Key('reset.backToSignIn'),
                    label: l10n.resetBackToSignIn,
                    onPressed: isSending ? null : _backToSignIn,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

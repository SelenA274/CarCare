import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../application/auth_form_controller.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_messages.dart';
import 'forgot_password_screen.dart';
import 'widgets/auth_split_layout.dart';
import 'widgets/email_field.dart';
import 'widgets/password_field.dart';

/// SCR-01 – Sign in / Register (PRD §10, W-01; Design System V1 split
/// design without tabs).
///
/// Implements FR-001 (registration), FR-002 (sign-in), the entry point to
/// FR-003 (password reset) and the connectivity notice / network errors of
/// FR-032. Navigation after success is handled by the auth gate.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.repository});

  final AuthRepository repository;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // One form key per mode. Switching mode swaps the Form, which clears the
  // previous mode's validation messages while the controllers keep the
  // typed email and password (fixes KI-1).
  final _formKeys = {
    AuthMode.signIn: GlobalKey<FormState>(),
    AuthMode.register: GlobalKey<FormState>(),
  };
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AuthFormController _controller = AuthFormController(
    widget.repository,
  );

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _controller.dispose();
    super.dispose();
  }

  bool get _isRegistration => _controller.mode == AuthMode.register;

  void _toggleMode() => _controller.setMode(
    _isRegistration ? AuthMode.signIn : AuthMode.register,
  );

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_controller.failure != null) {
      // A server error shown next to a field (forceErrorText) would make
      // validate() fail. Clear it and let the fields rebuild first, so a
      // retry is actually sent (fixes KI-2).
      _controller.clearFailure();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final form = _formKeys[_controller.mode]!.currentState;
    if (!(form?.validate() ?? false)) return;
    // Form contents are kept on failure so the user can retry (FR-032).
    await _controller.submit(email: _email.text, password: _password.text);
  }

  void _openForgotPassword() => Navigator.of(context).push(
    ForgotPasswordScreen.route(
      repository: widget.repository,
      initialEmail: _email.text,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final failure = _controller.failure;
        final busy = _controller.isSubmitting;

        // Field-specific server errors are shown next to the field
        // (NFR-10); all others in a banner above the button.
        final emailServerError = switch (failure) {
          AuthFailure.emailAlreadyInUse ||
          AuthFailure.invalidEmail => l10n.authFailureMessage(failure!),
          _ => null,
        };
        final passwordServerError = failure == AuthFailure.weakPassword
            ? l10n.authFailureMessage(failure!)
            : null;
        final bannerFailure =
            (emailServerError == null && passwordServerError == null)
            ? failure
            : null;

        return AuthSplitLayout(
          title: _isRegistration
              ? l10n.authRegisterTitle
              : l10n.authSignInTitle,
          subtitle: _isRegistration
              ? l10n.authRegisterSubtitle
              : l10n.authSignInSubtitle,
          child: AutofillGroup(
            child: Form(
              key: _formKeys[_controller.mode],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmailField(
                    key: const Key('auth.email'),
                    controller: _email,
                    enabled: !busy,
                    serverErrorText: emailServerError,
                    onChanged: (_) => _controller.clearFailure(),
                    validator: (value) {
                      final error = AuthValidators.email(value);
                      return error == null
                          ? null
                          : l10n.authFieldErrorMessage(error);
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PasswordField(
                    controller: _password,
                    enabled: !busy,
                    isRegistration: _isRegistration,
                    serverErrorText: passwordServerError,
                    onChanged: (_) => _controller.clearFailure(),
                    onSubmitted: _submit,
                    validator: (value) {
                      final error = AuthValidators.password(
                        value,
                        isRegistration: _isRegistration,
                      );
                      return error == null
                          ? null
                          : l10n.authFieldErrorMessage(error);
                    },
                  ),
                  if (!_isRegistration)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: const Key('auth.forgotPassword'),
                        onPressed: busy ? null : _openForgotPassword,
                        child: Text(l10n.authForgotPasswordLink),
                      ),
                    )
                  else
                    const SizedBox(height: AppSpacing.xl),
                  if (bannerFailure != null) ...[
                    MessageBanner.error(
                      key: const Key('auth.error'),
                      message: l10n.authFailureMessage(bannerFailure),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  AppPrimaryButton(
                    key: const Key('auth.submit'),
                    label: _isRegistration
                        ? l10n.authRegisterButton
                        : l10n.authSignInButton,
                    isLoading: busy,
                    loadingSemanticsLabel: l10n.authSubmitting,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _isRegistration
                            ? l10n.authHaveAccountPrompt
                            : l10n.authNoAccountPrompt,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextButton(
                        key: const Key('auth.switchMode'),
                        onPressed: busy ? null : _toggleMode,
                        child: Text(
                          _isRegistration
                              ? l10n.authSignInLink
                              : l10n.authRegisterLink,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: AppSpacing.xl),
                  MessageBanner.info(
                    key: const Key('auth.internetNotice'),
                    message: l10n.authInternetNotice,
                    icon: Icons.wifi,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

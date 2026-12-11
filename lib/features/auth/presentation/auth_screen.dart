import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/loading_button.dart';
import '../../../shared/widgets/message_banner.dart';
import '../application/auth_form_controller.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_messages.dart';
import 'forgot_password_dialog.dart';
import 'widgets/email_field.dart';
import 'widgets/password_field.dart';

/// SCR-01 – Sign in / Register (PRD §10, wireframe W-01).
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
  final _formKey = GlobalKey<FormState>();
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

  void _setMode(AuthMode mode) {
    _controller.setMode(mode);
    // Validation messages belong to the previous mode's rules.
    _formKey.currentState?.reset();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    _controller.clearFailure();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    // Form contents are kept on failure so the user can retry (FR-032).
    await _controller.submit(email: _email.text, password: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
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

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Header(),
                          const SizedBox(height: 32),
                          SegmentedButton<AuthMode>(
                            key: const Key('auth.modeTabs'),
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: AuthMode.signIn,
                                label: Text(l10n.authTabSignIn),
                              ),
                              ButtonSegment(
                                value: AuthMode.register,
                                label: Text(l10n.authTabRegister),
                              ),
                            ],
                            selected: {_controller.mode},
                            onSelectionChanged: busy
                                ? null
                                : (s) => _setMode(s.first),
                          ),
                          const SizedBox(height: 24),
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
                          const SizedBox(height: 16),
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
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                key: const Key('auth.forgotPassword'),
                                onPressed: busy
                                    ? null
                                    : () => ForgotPasswordDialog.show(
                                        context,
                                        repository: widget.repository,
                                        initialEmail: _email.text,
                                      ),
                                child: Text(l10n.authForgotPasswordLink),
                              ),
                            )
                          else
                            const SizedBox(height: 16),
                          if (bannerFailure != null) ...[
                            MessageBanner.error(
                              key: const Key('auth.error'),
                              message: l10n.authFailureMessage(bannerFailure),
                            ),
                            const SizedBox(height: 16),
                          ],
                          LoadingButton(
                            key: const Key('auth.submit'),
                            label: _isRegistration
                                ? l10n.authRegisterButton
                                : l10n.authSignInButton,
                            isLoading: busy,
                            loadingSemanticsLabel: l10n.authSubmitting,
                            onPressed: _submit,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _isRegistration
                                    ? l10n.authHaveAccountPrompt
                                    : l10n.authNoAccountPrompt,
                                style: theme.textTheme.bodyMedium,
                              ),
                              TextButton(
                                key: const Key('auth.switchMode'),
                                onPressed: busy
                                    ? null
                                    : () => _setMode(
                                        _isRegistration
                                            ? AuthMode.signIn
                                            : AuthMode.register,
                                      ),
                                child: Text(
                                  _isRegistration
                                      ? l10n.authSignInLink
                                      : l10n.authRegisterLink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          MessageBanner.info(
                            key: const Key('auth.internetNotice'),
                            message: l10n.authInternetNotice,
                            icon: Icons.wifi,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Logo, product name and tagline (W-01).
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              Icons.directions_car_outlined,
              size: 44,
              color: theme.colorScheme.onPrimary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.appTitle,
          style: theme.textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.appTagline,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

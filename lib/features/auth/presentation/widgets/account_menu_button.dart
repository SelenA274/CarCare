import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../account/presentation/account_settings_screen.dart';
import '../../../vehicles/application/garage_services.dart';
import '../../application/sign_out_controller.dart';
import '../../domain/auth_repository.dart';
import '../auth_messages.dart';

enum _AccountAction { settings, signOut }

/// Account menu for the signed-in app bar (PRD FR-004).
///
/// Holds "Sign out" today; later account actions (settings, SCR-13) belong
/// in the same menu. Signing out asks for confirmation first. After it
/// succeeds the auth gate shows SCR-01, so this widget does not navigate.
class AccountMenuButton extends StatefulWidget {
  const AccountMenuButton({
    super.key,
    required this.repository,
    this.services,
    this.ownerId,
  });

  final AuthRepository repository;

  /// With both, the menu also opens account settings (SCR-13, FR-004).
  final GarageServices? services;
  final String? ownerId;

  @override
  State<AccountMenuButton> createState() => _AccountMenuButtonState();
}

class _AccountMenuButtonState extends State<AccountMenuButton> {
  late final SignOutController _controller = SignOutController(
    widget.repository,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onSelected(_AccountAction action) async {
    switch (action) {
      case _AccountAction.settings:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AccountSettingsScreen(
              repository: widget.repository,
              services: widget.services!,
              ownerId: widget.ownerId!,
            ),
          ),
        );
      case _AccountAction.signOut:
        await _confirmAndSignOut();
    }
  }

  Future<void> _confirmAndSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const _SignOutDialog(),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final ok = await _controller.signOut();
    final failure = _controller.failure;
    if (!ok && failure != null) {
      messenger.showSnackBar(
        SnackBar(
          key: const Key('signOut.error'),
          content: Text(l10n.authFailureMessage(failure)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => PopupMenuButton<_AccountAction>(
        key: const Key('account.button'),
        // Also the screen-reader label.
        tooltip: l10n.accountMenuTooltip,
        icon: const Icon(Icons.account_circle_outlined),
        enabled: !_controller.isSigningOut,
        onSelected: _onSelected,
        itemBuilder: (context) => [
          if (widget.services != null && widget.ownerId != null)
            PopupMenuItem<_AccountAction>(
              key: const Key('account.settings'),
              value: _AccountAction.settings,
              child: Row(
                children: [
                  const Icon(Icons.manage_accounts_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l10n.accountSettingsMenuItem)),
                ],
              ),
            ),
          PopupMenuItem<_AccountAction>(
            key: const Key('account.signOut'),
            value: _AccountAction.signOut,
            child: Row(
              children: [
                const Icon(Icons.logout),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.signOutMenuItem)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmation before signing out. Returns `true` when confirmed.
class _SignOutDialog extends StatelessWidget {
  const _SignOutDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('signOut.dialog'),
      icon: const Icon(Icons.logout),
      title: Text(l10n.signOutDialogTitle),
      content: Text(l10n.signOutDialogBody),
      actions: [
        TextButton(
          key: const Key('signOut.cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.signOutCancel),
        ),
        FilledButton(
          key: const Key('signOut.confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.signOutConfirm),
        ),
      ],
    );
  }
}

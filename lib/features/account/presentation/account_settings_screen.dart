import 'package:flutter/material.dart';

import '../../../app/appearance/language_button.dart';
import '../../../app/appearance/language_preference.dart';
import '../../../app/appearance/theme_mode_button.dart';
import '../../../app/appearance/theme_preference.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../auth/application/sign_out_controller.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/auth_messages.dart';
import '../../find_my_car/application/parking_account_cleanup.dart';
import '../../reminders/application/reminder_notifier.dart';
import '../../vehicles/application/garage_services.dart';
import '../application/account_deletion.dart';
import 'home_tariff_dialog.dart';

/// SCR-13 account settings (PRD FR-004, FR-005): profile with the display
/// name, language, appearance, notification permission, home electricity tariff (FR-039),
/// sign-out and account deletion.
class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({
    super.key,
    required this.repository,
    required this.services,
    required this.ownerId,
    this.parkingCleanup,
  });

  final AuthRepository repository;
  final GarageServices services;

  /// Find My Car's part of account deletion, with the signed-in session's
  /// parking controller and reminder. Without it, but with Find My Car in
  /// this build, the spot and the marker are still deleted.
  final ParkingAccountCleanup? parkingCleanup;
  final String ownerId;

  static const int maxDisplayNameLength = 50;

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.repository.currentProfile()?.displayName ?? '',
  );
  late final SignOutController _signOut = SignOutController(widget.repository);
  late final AccountDeletionController? _deletion =
      widget.services.userRecord == null
      ? null
      : AccountDeletionController(
          auth: widget.repository,
          vehicles: widget.services.repository,
          userRecord: widget.services.userRecord!,
          notifications: widget.services.notifications,
          parking: widget.parkingCleanup ?? _parkingCleanupOf(widget.services),
        );

  static ParkingAccountCleanup? _parkingCleanupOf(GarageServices services) {
    final findMyCar = services.findMyCar;
    return findMyCar == null
        ? null
        : ParkingAccountCleanup(
            repository: findMyCar.repository,
            markers: findMyCar.markers,
          );
  }

  bool _savingName = false;
  NotificationPermission? _permission;

  bool _tariffLoading = true;
  bool _tariffFailed = false;
  int? _tariff;

  @override
  void initState() {
    super.initState();
    _loadPermission();
    _loadTariff();
  }

  Future<void> _loadTariff() async {
    setState(() {
      _tariffLoading = true;
      _tariffFailed = false;
    });
    int? tariff;
    var failed = false;
    try {
      tariff = await widget.services.settings.fetchHomeTariff(widget.ownerId);
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _tariffLoading = false;
      _tariffFailed = failed;
      _tariff = tariff;
    });
  }

  Future<void> _editTariff() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final change = await showHomeTariffDialog(
      context,
      settings: widget.services.settings,
      ownerId: widget.ownerId,
      current: _tariff,
    );
    if (change == null || !mounted) return;
    setState(() => _tariff = change.tariff);
    messenger.showSnackBar(
      SnackBar(
        key: const Key('accountSettings.tariffResult'),
        content: Text(
          change.tariff == null ? l10n.homeTariffRemoved : l10n.homeTariffSaved,
        ),
      ),
    );
  }

  Future<void> _loadPermission() async {
    final notifications = widget.services.notifications;
    if (notifications == null) return;
    final permission = await notifications.permission();
    if (mounted) setState(() => _permission = permission);
  }

  @override
  void dispose() {
    _name.dispose();
    _signOut.dispose();
    _deletion?.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (_savingName || !_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _savingName = true);
    String message;
    try {
      await widget.repository.updateDisplayName(_name.text);
      message = l10n.accountDisplayNameSaved;
    } catch (_) {
      message = l10n.accountDisplayNameSaveFailed;
    }
    if (!mounted) return;
    setState(() => _savingName = false);
    messenger.showSnackBar(
      SnackBar(
        key: const Key('accountSettings.nameResult'),
        content: Text(message),
      ),
    );
  }

  Future<void> _confirmAndSignOut() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
      ),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (await _signOut.signOut()) {
      // The auth gate below now shows SCR-01.
      navigator.popUntil((route) => route.isFirst);
    } else if (_signOut.failure != null) {
      messenger.showSnackBar(
        SnackBar(
          key: const Key('signOut.error'),
          content: Text(l10n.authFailureMessage(_signOut.failure!)),
        ),
      );
    }
  }

  Future<void> _confirmAndDelete() async {
    final deletion = _deletion;
    if (deletion == null) return;
    final password = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (password == null || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final ok = await deletion.delete(
      ownerId: widget.ownerId,
      password: password,
    );
    if (ok) {
      messenger.showSnackBar(
        SnackBar(
          key: const Key('accountDelete.done'),
          content: Text(l10n.accountDeleted),
        ),
      );
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        key: const Key('accountDelete.error'),
        duration: const Duration(seconds: 8),
        content: Text(switch (deletion.failure) {
          AccountDeletionFailure.wrongPassword =>
            l10n.accountDeleteWrongPassword,
          AccountDeletionFailure.network => l10n.accountDeleteNetwork,
          _ => l10n.accountDeleteFailed,
        }),
      ),
    );
  }

  String _permissionText(AppLocalizations l10n) =>
      switch (widget.services.notifications == null ? null : _permission) {
        NotificationPermission.granted => l10n.accountNotificationsGranted,
        NotificationPermission.notRequested =>
          l10n.accountNotificationsNotRequested,
        NotificationPermission.denied => l10n.accountNotificationsDenied,
        null =>
          widget.services.notifications == null
              ? l10n.accountNotificationsUnavailable
              : '…',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final profile = widget.repository.currentProfile();
    final language = LanguageControllerScope.maybeOf(context);
    final deletion = _deletion;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Text(title, style: theme.textTheme.titleMedium),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountSettingsTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_signOut, ?deletion]),
          builder: (context, _) {
            final busy =
                _signOut.isSigningOut || (deletion?.isDeleting ?? false);
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                section(l10n.accountProfileSection),
                ListTile(
                  key: const Key('accountSettings.email'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.email_outlined),
                  title: Text(l10n.accountEmailLabel),
                  subtitle: Text(
                    profile?.email ?? '',
                    textDirection: TextDirection.ltr,
                  ),
                ),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    key: const Key('accountSettings.displayName'),
                    controller: _name,
                    enabled: !busy,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _saveName(),
                    decoration: InputDecoration(
                      labelText: l10n.accountDisplayNameLabel,
                      helperText: l10n.accountDisplayNameHint,
                    ),
                    validator: (value) =>
                        (value ?? '').trim().length >
                            AccountSettingsScreen.maxDisplayNameLength
                        ? l10n.accountDisplayNameTooLong
                        : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton.tonal(
                    key: const Key('accountSettings.saveName'),
                    onPressed: busy || _savingName ? null : _saveName,
                    child: Text(l10n.accountDisplayNameSave),
                  ),
                ),
                section(l10n.accountPreferencesSection),
                if (language != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.translate),
                    title: Text(l10n.accountLanguageLabel),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: SegmentedButton<String>(
                        key: const Key('accountSettings.language'),
                        segments: [
                          for (final code in const ['he', 'en'])
                            ButtonSegment(
                              value: code,
                              label: Text(
                                LanguageButton.nameOf(l10n, code),
                                key: Key('accountSettings.language.$code'),
                              ),
                            ),
                        ],
                        selected: {language.locale.languageCode},
                        onSelectionChanged: (s) =>
                            language.setLanguage(s.single),
                      ),
                    ),
                  ),
                ListTile(
                  key: const Key('accountSettings.appearance'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(l10n.accountAppearanceLabel),
                  subtitle: Text(
                    ThemeModeButton.labelFor(
                      l10n,
                      ThemeControllerScope.of(context).preference,
                    ),
                  ),
                  trailing: const ThemeModeButton(),
                ),
                ListTile(
                  key: const Key('accountSettings.notifications'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_outlined),
                  title: Text(l10n.accountNotificationsLabel),
                  subtitle: Text(_permissionText(l10n)),
                  trailing:
                      _permission == NotificationPermission.denied ||
                          _permission == NotificationPermission.notRequested
                      ? TextButton(
                          key: const Key('accountSettings.openSettings'),
                          onPressed: () async {
                            await widget.services.notifications?.openSettings();
                            await _loadPermission();
                          },
                          child: Text(l10n.accountNotificationsOpenSettings),
                        )
                      : null,
                ),
                // Home electricity tariff (FUEL-FR-15, W-13).
                ListTile(
                  key: const Key('accountSettings.tariff'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.bolt_outlined),
                  title: Text(l10n.homeTariffLabel),
                  subtitle: Text(
                    _tariffLoading
                        ? '…'
                        : _tariffFailed
                        ? l10n.homeTariffLoadFailed
                        : _tariff == null
                        ? l10n.homeTariffNotSet
                        : l10n.formatTariff(_tariff!),
                  ),
                  trailing: _tariffLoading
                      ? null
                      : Icon(
                          _tariffFailed ? Icons.refresh : Icons.edit_outlined,
                        ),
                  onTap: busy || _tariffLoading
                      ? null
                      : _tariffFailed
                      ? _loadTariff
                      : _editTariff,
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                  key: const Key('accountSettings.signOut'),
                  onPressed: busy ? null : _confirmAndSignOut,
                  icon: const Icon(Icons.logout),
                  label: Text(l10n.signOutMenuItem),
                ),
                if (deletion != null) ...[
                  section(l10n.accountDangerSection),
                  FilledButton.icon(
                    key: const Key('accountSettings.delete'),
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                    ),
                    onPressed: busy ? null : _confirmAndDelete,
                    icon: deletion.isDeleting
                        ? SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.onError,
                            ),
                          )
                        : const Icon(Icons.delete_forever_outlined),
                    label: Text(l10n.accountDeleteButton),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Shows what is deleted and asks for the password. Returns the password,
/// or `null` when cancelled.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('accountDelete.dialog'),
      icon: const Icon(Icons.delete_forever_outlined),
      title: Text(l10n.accountDeleteTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.accountDeleteBody),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('accountDelete.password'),
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.accountDeletePasswordLabel,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('accountDelete.cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.accountDeleteCancel),
        ),
        FilledButton(
          key: const Key('accountDelete.confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_password.text),
          child: Text(l10n.accountDeleteConfirm),
        ),
      ],
    );
  }
}

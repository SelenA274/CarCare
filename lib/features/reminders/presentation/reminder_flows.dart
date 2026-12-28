import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../maintenance/presentation/maintenance_flows.dart';
import '../../maintenance/presentation/maintenance_form_screen.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/reminder_notifier.dart';
import '../domain/reminder.dart';

/// Asks for notification permission in context (D6), after the user saved
/// something that creates a reminder (REM-FR-03, REM-FR-06):
///
/// * not asked yet: a short explanation first, once, then the system
///   dialog if the user continues;
/// * declined: a message that the notification may not arrive and the
///   reminder is shown in the app (REM-AC-04);
/// * granted, or no notifications in this build: nothing more, except
///   the exact-alarm explanation below.
///
/// Once notifications are allowed, exact alarms are asked for in the same
/// context ([askForExactAlarmsInContext]). Never asked at app start.
///
/// [reportDenied] `false` skips the declined message (when another result
/// message follows at once and would replace it; SCR-09 still shows the
/// banner).
Future<void> askForNotificationsInContext(
  BuildContext context,
  GarageServices services, {
  bool reportDenied = true,
}) async {
  final notifier = services.notifications;
  if (notifier == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final permission = await notifier.permission();
  switch (permission) {
    case NotificationPermission.granted:
      if (context.mounted) await askForExactAlarmsInContext(context, services);
      return;
    case NotificationPermission.denied:
      if (!reportDenied) return;
      showResultSnackBar(
        messenger,
        key: const Key('notifications.deniedSaved'),
        message: l10n.notificationsDeniedSaved,
        success: false,
      );
    case NotificationPermission.notRequested:
      if (await notifier.wasExplained() || !context.mounted) return;
      await notifier.markExplained();
      if (!context.mounted) return;
      final allow = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('notifications.prompt'),
          icon: const Icon(Icons.notifications_active_outlined),
          title: Text(l10n.notificationsPromptTitle),
          content: Text(l10n.notificationsPromptBody),
          actions: [
            TextButton(
              key: const Key('notifications.promptLater'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.notificationsPromptLater),
            ),
            FilledButton(
              key: const Key('notifications.promptAllow'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.notificationsPromptAllow),
            ),
          ],
        ),
      );
      if (!(allow ?? false)) return;
      final after = await notifier.requestPermission();
      if (after == NotificationPermission.granted && context.mounted) {
        await askForExactAlarmsInContext(context, services);
      }
  }
}

/// Asks, once and in context, to allow exact alarms ("Alarms & reminders",
/// SCHEDULE_EXACT_ALARM) so that reminders arrive at 09:00 (G5). Explains
/// why first; "Open settings" opens the system screen. Declining keeps
/// approximate scheduling, and SCR-09 keeps offering it in a banner.
Future<void> askForExactAlarmsInContext(
  BuildContext context,
  GarageServices services,
) async {
  final notifier = services.notifications;
  if (notifier == null) return;
  if (await notifier.canScheduleExact()) return;
  if (await notifier.wasExactExplained() || !context.mounted) return;
  await notifier.markExactExplained();
  if (!context.mounted) return;
  final allow = await showExactAlarmsExplanation(context);
  if (allow) await notifier.requestExactPermission();
}

/// The explanation before the system "Alarms & reminders" screen.
/// Returns whether the user chose to continue.
Future<bool> showExactAlarmsExplanation(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final allow = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('exactAlarms.prompt'),
      icon: const Icon(Icons.alarm_on_outlined),
      title: Text(l10n.exactAlarmsPromptTitle),
      content: Text(l10n.exactAlarmsPromptBody),
      actions: [
        TextButton(
          key: const Key('exactAlarms.promptLater'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.notificationsPromptLater),
        ),
        FilledButton(
          key: const Key('exactAlarms.promptAllow'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.exactAlarmsPromptAllow),
        ),
      ],
    ),
  );
  return allow ?? false;
}

/// SCR-09 permission banner (REM-FR-06, REM-FR-08): shown while
/// notifications are not allowed, with the way to allow them. Checked
/// again when the app returns from the device settings.
class NotificationPermissionBanner extends StatefulWidget {
  const NotificationPermissionBanner({super.key, required this.notifier});

  final ReminderNotifier notifier;

  @override
  State<NotificationPermissionBanner> createState() =>
      _NotificationPermissionBannerState();
}

class _NotificationPermissionBannerState
    extends State<NotificationPermissionBanner> {
  NotificationPermission? _permission;
  bool _exact = true;
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: _check,
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lifecycle; // starts listening
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final permission = await widget.notifier.permission();
    final exact = await widget.notifier.canScheduleExact();
    if (mounted) {
      setState(() {
        _permission = permission;
        _exact = exact;
      });
    }
  }

  Future<void> _act() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_permission == NotificationPermission.notRequested) {
        // The user asked for it here: the in-app explanation is the
        // banner itself (D6).
        await widget.notifier.markExplained();
        final permission = await widget.notifier.requestPermission();
        if (mounted) setState(() => _permission = permission);
      } else if (_permission == NotificationPermission.granted) {
        // Exact alarms: the banner is the context; explain, then settings.
        await widget.notifier.markExactExplained();
        if (!mounted || !await showExactAlarmsExplanation(context)) return;
        final exact = await widget.notifier.requestExactPermission();
        if (mounted) setState(() => _exact = exact);
      } else {
        await widget.notifier.openSettings();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final permission = _permission;
    if (permission == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    if (permission == NotificationPermission.granted) {
      if (_exact) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          key: const Key('reminders.exactBanner'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MessageBanner.info(
              message: l10n.exactAlarmsBanner,
              icon: Icons.alarm_outlined,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('reminders.exactAction'),
                onPressed: _busy ? null : _act,
                icon: const Icon(Icons.alarm_on_outlined),
                label: Text(l10n.exactAlarmsAllow),
              ),
            ),
          ],
        ),
      );
    }
    final denied = permission == NotificationPermission.denied;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        key: const Key('reminders.permissionBanner'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MessageBanner.info(
            key: Key(
              denied ? 'reminders.permissionDenied' : 'reminders.permissionAsk',
            ),
            message: denied
                ? l10n.notificationsOffBanner
                : l10n.notificationsAskBanner,
            icon: denied
                ? Icons.notifications_off_outlined
                : Icons.notifications_active_outlined,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('reminders.permissionAction'),
              onPressed: _busy ? null : _act,
              icon: Icon(
                denied ? Icons.settings_outlined : Icons.notifications_outlined,
              ),
              label: Text(
                denied
                    ? l10n.notificationsOpenSettings
                    : l10n.notificationsAllow,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Mark as done" of a next-service reminder (REM-FR-05, REM-AC-03): the
/// maintenance form, preset to a periodic service of today, saves the
/// record and completes the reminder in one write. Afterwards the
/// next-service suggestion is offered for the new periodic service
/// (FR-036), as after any periodic service.
///
/// Returns `true` when the service was saved and the reminder completed.
Future<bool> openServiceCompletion(
  BuildContext context, {
  required GarageServices services,
  required String ownerId,
  required Vehicle vehicle,
  required Reminder reminder,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final result = await Navigator.of(context).push(
    MaintenanceFormScreen.route(
      services: services,
      ownerId: ownerId,
      vehicleId: vehicle.id,
      vehicleName: vehicle.displayName,
      initialType: MaintenanceEventType.periodicService,
      title: l10n.reminderCompleteServiceTitle,
      note: l10n.reminderCompleteServiceNote,
      saveNew: ({required recordId, required details, attachment}) =>
          services.reminders.completeWithMaintenance(
            ownerId: ownerId,
            vehicleId: vehicle.id,
            reminderId: reminder.id,
            recordId: recordId,
            details: details,
            attachment: attachment,
          ),
    ),
  );
  if (result == null) return false;
  showResultSnackBar(
    messenger,
    key: const Key('reminder.serviceCompleted'),
    message: l10n.reminderServiceCompleted,
  );
  if (result.details.type == MaintenanceEventType.periodicService &&
      context.mounted) {
    await offerNextServiceReminder(
      context,
      services: services,
      ownerId: ownerId,
      vehicleId: vehicle.id,
      recordId: result.recordId,
      serviceDate: result.details.date,
    );
  }
  return true;
}

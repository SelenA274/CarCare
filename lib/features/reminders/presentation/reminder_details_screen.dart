import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/application/live_list.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../maintenance/presentation/maintenance_details_screen.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/reminder.dart';
import 'reminder_flows.dart';
import 'reminder_messages.dart';
import 'widgets/reminder_tile.dart';
import '../../../app/motion.dart';

/// Reminder details (REM-FR-05): opened from the list, the dashboard or a
/// notification. Shows the reminder live and offers "Mark as done" and
/// turning it off or on. Every change is shown only after the server
/// confirmed it; a failure is reported and nothing looks saved
/// (REM-FR-11, REM-AC-11).
class ReminderDetailsScreen extends StatefulWidget {
  const ReminderDetailsScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
    required this.reminderId,
    this.now,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;
  final String reminderId;
  final DateTime? now;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
    required String reminderId,
  }) => MaterialPageRoute<void>(
    builder: (_) => ReminderDetailsScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
      reminderId: reminderId,
    ),
  );

  @override
  State<ReminderDetailsScreen> createState() => _ReminderDetailsScreenState();
}

class _ReminderDetailsScreenState extends State<ReminderDetailsScreen> {
  late final LiveList<Reminder> _reminders = LiveList(
    () => widget.services.reminders.watchReminders(
      widget.garage.ownerId,
      widget.vehicleId,
    ),
  )..start();
  final ActionRunner _action = ActionRunner();

  @override
  void dispose() {
    _reminders.dispose();
    _action.dispose();
    super.dispose();
  }

  String get _ownerId => widget.garage.ownerId;

  Future<void> _markDone(Vehicle vehicle, Reminder reminder) async {
    final l10n = AppLocalizations.of(context);
    if (reminder.type == ReminderType.nextService) {
      await openServiceCompletion(
        context,
        services: widget.services,
        ownerId: _ownerId,
        vehicle: vehicle,
        reminder: reminder,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('reminder.confirmDone'),
        title: Text(l10n.reminderMarkDoneTitle),
        content: Text(l10n.reminderMarkDoneBody),
        actions: [
          TextButton(
            key: const Key('reminder.confirmDoneCancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('reminder.confirmDoneOk'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reminderMarkDone),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _action.run(
      () => widget.services.reminders.complete(
        ownerId: _ownerId,
        vehicleId: widget.vehicleId,
        reminderId: reminder.id,
      ),
    );
    if (ok) {
      showResultSnackBar(
        messenger,
        key: const Key('reminder.completed'),
        message: l10n.reminderCompleted,
      );
    }
  }

  Future<void> _setEnabled(Reminder reminder, bool enabled) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _action.run(
      () => widget.services.reminders.setEnabled(
        ownerId: _ownerId,
        vehicleId: widget.vehicleId,
        reminderId: reminder.id,
        enabled: enabled,
      ),
    );
    if (ok) {
      showResultSnackBar(
        messenger,
        key: Key(enabled ? 'reminder.turnedOn' : 'reminder.turnedOff'),
        message: enabled ? l10n.reminderTurnedOn : l10n.reminderTurnedOff,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, _reminders, _action]),
      builder: (context, _) {
        final vehicle = widget.garage.vehicleById(widget.vehicleId);
        Reminder? reminder;
        for (final r in _reminders.items) {
          if (r.id == widget.reminderId) reminder = r;
        }
        final Widget body;
        if (vehicle == null || !vehicle.isActive) {
          // D11: an archived or deleted vehicle's reminders are not shown.
          body = MessageBanner.info(
            key: const Key('reminder.unavailable'),
            message: l10n.reminderUnavailable,
            icon: Icons.info_outline,
          );
        } else if (_reminders.isLoading) {
          body = const RecordsLoadingView();
        } else if (_reminders.failure != null && !_reminders.hasData) {
          body = RecordsErrorView(
            failure: _reminders.failure!,
            onRetry: _reminders.retry,
          );
        } else if (reminder == null) {
          body = MessageBanner.info(
            key: const Key('reminder.notFound'),
            message: l10n.reminderNotFound,
            icon: Icons.info_outline,
          );
        } else {
          body = _details(context, l10n, vehicle, reminder);
        }
        return PopScope(
          canPop: !_action.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: Semantics(
                header: true,
                child: Text(l10n.reminderDetailsTitle),
              ),
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  ContentWidth(
                    child: ContentFade(
                      phase: _reminders.isLoading
                          ? ContentPhase.loading
                          : _reminders.failure != null && !_reminders.hasData
                          ? ContentPhase.error
                          : ContentPhase.content,
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _details(
    BuildContext context,
    AppLocalizations l10n,
    Vehicle vehicle,
    Reminder reminder,
  ) {
    final theme = Theme.of(context);
    final today = CalendarDate.today(widget.now);
    final state = reminder.stateOn(today);
    final timing = l10n.reminderTiming(reminder, today);
    final busy = _action.isBusy;
    final notifies = state == ReminderState.upcoming;
    final note = switch (state) {
      ReminderState.overdue => l10n.reminderOverdueNote,
      ReminderState.disabled => l10n.reminderDisabledNote,
      _ => null,
    };
    return Column(
      key: const Key('reminder.details'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: l10n.reminderTypeLabel(reminder.type),
          trailing: ReminderStateTag(state: state),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledValue(
                label: l10n.reminderVehicleLabel,
                value: vehicle.displayName,
              ),
              LabeledValue(
                label: l10n.reminderDueLabel,
                value: timing == null
                    ? l10n.formatDate(reminder.dueDate)
                    : '${l10n.formatDate(reminder.dueDate)} · $timing',
              ),
              LabeledValue(
                label: l10n.reminderStatusLabel,
                value: l10n.reminderStateLabel(state),
              ),
              LabeledValue(
                label: l10n.reminderNotificationsLabel,
                value: notifies
                    ? l10n.reminderNotificationsSchedule
                    : l10n.reminderNotificationsNone,
              ),
            ],
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.md),
          MessageBanner.info(
            key: const Key('reminder.stateNote'),
            message: note,
            icon: reminderStateIcon(state),
          ),
        ],
        if (reminder.isFromVehicleDate &&
            reminder.status != ReminderStatus.completed) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.reminderFromVehicleNote,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (reminder.completedRecordId != null) ...[
          const SizedBox(height: AppSpacing.md),
          _LinkedRecord(
            garage: widget.garage,
            services: widget.services,
            vehicleId: vehicle.id,
            recordId: reminder.completedRecordId!,
          ),
        ],
        if (_action.failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          MessageBanner.error(
            key: const Key('reminder.error'),
            message: l10n.reminderActionFailed(
              l10n.dataFailureMessage(_action.failure!),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (reminder.canComplete) ...[
          AppPrimaryButton(
            key: const Key('reminder.markDone'),
            label: l10n.reminderMarkDone,
            icon: Icons.check,
            isLoading: busy,
            loadingSemanticsLabel: l10n.recordSaving,
            onPressed: busy ? null : () => _markDone(vehicle, reminder),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (reminder.canDisable)
          AppSecondaryButton(
            key: const Key('reminder.turnOff'),
            label: l10n.reminderTurnOff,
            icon: Icons.notifications_off_outlined,
            onPressed: busy ? null : () => _setEnabled(reminder, false),
          ),
        if (reminder.canEnable)
          AppPrimaryButton(
            key: const Key('reminder.turnOn'),
            label: l10n.reminderTurnOn,
            icon: Icons.notifications_active_outlined,
            isLoading: busy,
            loadingSemanticsLabel: l10n.recordSaving,
            onPressed: busy ? null : () => _setEnabled(reminder, true),
          ),
      ],
    );
  }
}

/// The maintenance record saved when a next-service reminder was completed,
/// or a note that it was deleted later (D12).
class _LinkedRecord extends StatefulWidget {
  const _LinkedRecord({
    required this.garage,
    required this.services,
    required this.vehicleId,
    required this.recordId,
  });

  final GarageController garage;
  final GarageServices services;
  final String vehicleId;
  final String recordId;

  @override
  State<_LinkedRecord> createState() => _LinkedRecordState();
}

class _LinkedRecordState extends State<_LinkedRecord> {
  late final LiveList<MaintenanceRecord> _records = LiveList(
    () => widget.services.maintenance.watchRecords(
      widget.garage.ownerId,
      widget.vehicleId,
    ),
  )..start();

  @override
  void dispose() {
    _records.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _records,
      builder: (context, _) {
        if (!_records.hasData) return const SizedBox.shrink();
        final exists = _records.items.any((r) => r.id == widget.recordId);
        if (!exists) {
          return MessageBanner.info(
            key: const Key('reminder.recordDeleted'),
            message: l10n.reminderRecordDeleted,
            icon: Icons.info_outline,
          );
        }
        return AppSecondaryButton(
          key: const Key('reminder.openRecord'),
          label: l10n.reminderOpenRecord,
          icon: Icons.build_circle_outlined,
          onPressed: () => Navigator.of(context).push(
            MaintenanceDetailsScreen.route(
              garage: widget.garage,
              services: widget.services,
              vehicleId: widget.vehicleId,
              recordId: widget.recordId,
            ),
          ),
        );
      },
    );
  }
}

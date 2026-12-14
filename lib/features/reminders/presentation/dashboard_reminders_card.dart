import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/live_list.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/reminder.dart';
import 'reminder_details_screen.dart';
import 'reminders_screen.dart';
import 'widgets/reminder_tile.dart';

/// Dashboard (SCR-02) reminders of the selected vehicle (REM-FR-09,
/// REM-AC-09): every overdue reminder, marked "Overdue", then the next
/// three upcoming ones (D10), with a link to SCR-09.
class DashboardRemindersCard extends StatefulWidget {
  const DashboardRemindersCard({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicle,
    this.now,
  });

  final GarageController garage;
  final GarageServices services;
  final Vehicle vehicle;
  final DateTime? now;

  @override
  State<DashboardRemindersCard> createState() => _DashboardRemindersCardState();
}

class _DashboardRemindersCardState extends State<DashboardRemindersCard> {
  late LiveList<Reminder> _reminders = _create();

  LiveList<Reminder> _create() => LiveList(
    () => widget.services.reminders.watchReminders(
      widget.garage.ownerId,
      widget.vehicle.id,
    ),
  )..start();

  @override
  void didUpdateWidget(DashboardRemindersCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicle.id != widget.vehicle.id) {
      _reminders.dispose();
      _reminders = _create();
    }
  }

  @override
  void dispose() {
    _reminders.dispose();
    super.dispose();
  }

  void _push(Route<void> route) => Navigator.of(context).push(route);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final today = CalendarDate.today(widget.now);
    return ListenableBuilder(
      listenable: _reminders,
      builder: (context, _) {
        final Widget content;
        if (_reminders.isLoading) {
          content = const RecordsLoadingView();
        } else if (_reminders.failure != null && !_reminders.hasData) {
          content = RecordsErrorView(
            failure: _reminders.failure!,
            onRetry: _reminders.retry,
          );
        } else {
          final shown = ReminderLists.of(
            _reminders.items,
            today,
          ).forDashboard();
          content = shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    l10n.dashboardRemindersEmpty,
                    key: const Key('dashboard.remindersEmpty'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in shown)
                      ReminderTile(
                        reminder: r,
                        today: today,
                        onTap: () => _push(
                          ReminderDetailsScreen.route(
                            garage: widget.garage,
                            services: widget.services,
                            vehicleId: r.vehicleId,
                            reminderId: r.id,
                          ),
                        ),
                      ),
                  ],
                );
        }
        return Column(
          key: const Key('dashboard.reminders'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              header: true,
              child: Text(
                l10n.remindersTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            content,
            AppSecondaryButton(
              key: const Key('dashboard.allReminders'),
              label: l10n.dashboardRemindersAll,
              icon: Icons.notifications_outlined,
              onPressed: () => _push(
                RemindersScreen.route(
                  garage: widget.garage,
                  services: widget.services,
                  vehicleId: widget.vehicle.id,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

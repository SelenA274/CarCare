import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/live_list.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../find_my_car/domain/parking_notification.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/reminder.dart';
import '../domain/reminder_schedule.dart';
import 'reminder_details_screen.dart';
import 'reminder_flows.dart';
import 'widgets/reminder_tile.dart';
import '../../../app/motion.dart';

/// SCR-09 – Reminders (REM-FR-08, W09).
///
/// The reminders of one active vehicle, with a selector when there are
/// several (D10), in three tabs: upcoming (turned-off reminders included,
/// labelled "Off"), overdue and completed, each with a clear empty state.
/// Archived vehicles are not offered (D11). A banner explains when
/// notifications are not allowed (REM-FR-06).
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({
    super.key,
    required this.garage,
    required this.services,
    required this.vehicleId,
    this.now,
  });

  final GarageController garage;
  final GarageServices services;

  /// The vehicle shown first.
  final String vehicleId;

  /// Today, for tests.
  final DateTime? now;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    required String vehicleId,
  }) => MaterialPageRoute<void>(
    builder: (_) => RemindersScreen(
      garage: garage,
      services: services,
      vehicleId: vehicleId,
    ),
  );

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late String _vehicleId = widget.vehicleId;
  LiveList<Reminder>? _reminders;
  String? _listVehicleId;

  @override
  void dispose() {
    _reminders?.dispose();
    super.dispose();
  }

  /// The list of [vehicleId], created when the vehicle changes.
  LiveList<Reminder> _listOf(String vehicleId) {
    final current = _reminders;
    if (current != null && _listVehicleId == vehicleId) return current;
    current?.dispose();
    _listVehicleId = vehicleId;
    return _reminders = LiveList(
      () => widget.services.reminders.watchReminders(
        widget.garage.ownerId,
        vehicleId,
      ),
    )..start();
  }

  void _open(Reminder reminder) => Navigator.of(context).push(
    ReminderDetailsScreen.route(
      garage: widget.garage,
      services: widget.services,
      vehicleId: reminder.vehicleId,
      reminderId: reminder.id,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.garage,
      builder: (context, _) {
        final active = widget.garage.activeVehicles;
        Vehicle? vehicle;
        for (final v in active) {
          if (v.id == _vehicleId) vehicle = v;
        }
        vehicle ??= active.isEmpty ? null : active.first;
        if (vehicle == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.remindersTitle)),
            body: ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                ContentWidth(
                  child: RecordsEmptyState(
                    key: const Key('reminders.noVehicle'),
                    icon: Icons.directions_car_outlined,
                    title: l10n.remindersTitle,
                    body: l10n.remindersNoVehicle,
                  ),
                ),
              ],
            ),
          );
        }
        final list = _listOf(vehicle.id);
        return ListenableBuilder(
          listenable: list,
          builder: (context, _) =>
              _scaffold(context, l10n, active, vehicle!, list),
        );
      },
    );
  }

  Widget _scaffold(
    BuildContext context,
    AppLocalizations l10n,
    List<Vehicle> vehicles,
    Vehicle vehicle,
    LiveList<Reminder> list,
  ) {
    final today = CalendarDate.today(widget.now);
    final lists = ReminderLists.of(list.items, today);
    final ready = list.hasData;
    String tab(String label, int count) =>
        ready ? l10n.remindersTabWithCount(label, count) : label;
    final notifier = widget.services.notifications;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Semantics(header: true, child: Text(l10n.remindersTitle)),
          actions: [
            if (kDebugMode && notifier != null)
              _DebugMenu(
                services: widget.services,
                ownerId: widget.garage.ownerId,
                vehicle: vehicle,
                reminders: list.items,
              ),
          ],
          bottom: TabBar(
            key: const Key('reminders.tabs'),
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(
                key: const Key('reminders.tab.upcoming'),
                text: tab(l10n.remindersTabUpcoming, lists.upcoming.length),
              ),
              Tab(
                key: const Key('reminders.tab.overdue'),
                text: tab(l10n.remindersTabOverdue, lists.overdue.length),
              ),
              Tab(
                key: const Key('reminders.tab.completed'),
                text: tab(l10n.remindersTabCompleted, lists.completed.length),
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: ContentFade(
            phase: list.isLoading
                ? ContentPhase.loading
                : list.failure != null && !list.hasData
                ? ContentPhase.error
                : ContentPhase.content,
            child: Builder(
              builder: (context) {
                // Scrolls with each tab, so it fits on small screens with
                // large text.
                final header = _header(context, l10n, vehicles, vehicle);
                if (list.isLoading) {
                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.page),
                    children: [
                      ContentWidth(child: header),
                      const ContentWidth(child: RecordsLoadingView()),
                    ],
                  );
                }
                if (list.failure != null && !list.hasData) {
                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.page),
                    children: [
                      ContentWidth(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            RecordsErrorView(
                              failure: list.failure!,
                              onRetry: list.retry,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return TabBarView(
                  children: [
                    _tabList(
                      const Key('reminders.upcomingList'),
                      header,
                      lists.upcoming,
                      today,
                      Icons.event_available_outlined,
                      l10n.remindersEmptyUpcomingTitle,
                      l10n.remindersEmptyUpcomingBody,
                    ),
                    _tabList(
                      const Key('reminders.overdueList'),
                      header,
                      lists.overdue,
                      today,
                      Icons.warning_amber_rounded,
                      l10n.remindersEmptyOverdueTitle,
                      l10n.remindersEmptyOverdueBody,
                    ),
                    _tabList(
                      const Key('reminders.completedList'),
                      header,
                      lists.completed,
                      today,
                      Icons.task_alt,
                      l10n.remindersEmptyCompletedTitle,
                      l10n.remindersEmptyCompletedBody,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The vehicle (selector when there are several) and the permission
  /// banner.
  Widget _header(
    BuildContext context,
    AppLocalizations l10n,
    List<Vehicle> vehicles,
    Vehicle vehicle,
  ) {
    final notifier = widget.services.notifications;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vehicles.length > 1)
          KeyedSubtree(
            key: ValueKey(vehicle.id),
            child: DropdownButtonFormField<String>(
              key: const Key('reminders.vehicleSelector'),
              initialValue: vehicle.id,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.dashboardSelectedVehicle,
              ),
              onChanged: (id) {
                if (id != null) setState(() => _vehicleId = id);
              },
              items: [
                for (final v in vehicles)
                  DropdownMenuItem(
                    value: v.id,
                    child: Text(
                      '${v.displayName} (${v.details.year})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          )
        else
          Text(
            vehicle.displayName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        const SizedBox(height: AppSpacing.md),
        if (notifier != null) NotificationPermissionBanner(notifier: notifier),
      ],
    );
  }

  Widget _tabList(
    Key key,
    Widget header,
    List<Reminder> reminders,
    DateTime today,
    IconData emptyIcon,
    String emptyTitle,
    String emptyBody,
  ) => ListView(
    key: key,
    padding: const EdgeInsets.all(AppSpacing.page),
    children: [
      ContentWidth(child: header),
      ContentWidth(
        child: reminders.isEmpty
            ? RecordsEmptyState(
                icon: emptyIcon,
                title: emptyTitle,
                body: emptyBody,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final r in reminders)
                    ReminderTile(
                      reminder: r,
                      today: today,
                      onTap: () => _open(r),
                    ),
                ],
              ),
      ),
    ],
  );
}

/// Debug builds only (D9): test notifications through the same channel
/// and scheduling mode as reminders, to measure delivery (G5, REM-AC-12).
/// Test ids are negative, so reminder syncing never cancels them.
///
/// * now: one notification at once;
/// * minutes: 10, one a minute from now (quick check);
/// * nine: 10 at 09:00–09:09 tomorrow. Scheduled hours ahead like a real
///   reminder, so Android applies the same delivery window to them;
/// * tap: one notification in a minute that opens this vehicle's first
///   reminder, to test opening it from a closed app;
/// * clear: removes every test notification (negative ids).
///
/// Tests are scheduled exactly when exact alarms are allowed, like
/// reminders.
class _DebugMenu extends StatelessWidget {
  const _DebugMenu({
    required this.services,
    required this.ownerId,
    required this.vehicle,
    required this.reminders,
  });

  final GarageServices services;
  final String ownerId;
  final Vehicle vehicle;
  final List<Reminder> reminders;

  static const int _count = 10;

  Future<void> _run(BuildContext context, _DebugTest test) async {
    final notifier = services.notifications!;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final channel = (
      name: l10n.notificationChannelName,
      description: l10n.notificationChannelDescription,
    );
    final time = DateFormat.Hms(l10n.localeName);
    final start = DateTime.now();
    final exact = await notifier.canScheduleExact();
    if (test == _DebugTest.clear) {
      // Scheduled and already shown ones (cancel removes both).
      final ids = {
        // The parking reminder (Find My Car) is not a test notification.
        for (final id in await notifier.pendingIds())
          if (id < 0 && id != ParkingNotification.id) id,
        -1,
        -301,
        for (var i = 1; i <= _count; i++) ...[-100 - i, -200 - i],
      };
      for (final id in ids) {
        await notifier.cancel(id);
      }
      return;
    }
    if (test == _DebugTest.tap) {
      if (reminders.isEmpty) return;
      final at = start.add(const Duration(minutes: 1));
      await notifier.schedule(
        id: -301,
        fireAt: at,
        texts: (
          title: l10n.notificationTestTitle(1),
          body: l10n.notificationBody(vehicle.displayName),
        ),
        channel: channel,
        exact: exact,
        payload: ReminderPayload.encode(
          ownerId: ownerId,
          vehicleId: vehicle.id,
          reminderId: reminders.first.id,
        ),
      );
      debugPrint(
        '[CarCare][G5] tap test scheduled for ${at.toIso8601String()}',
      );
      return;
    }
    if (test == _DebugTest.now) {
      await notifier.showNow(
        id: -1,
        texts: (
          title: l10n.notificationTestTitle(1),
          body: l10n.notificationTestBody(time.format(start)),
        ),
        channel: channel,
      );
      return;
    }
    final tomorrow = DateTime(start.year, start.month, start.day + 1);
    DateTime fireAt(int i) => test == _DebugTest.minutes
        ? start.add(Duration(minutes: i))
        : DateTime(
            tomorrow.year,
            tomorrow.month,
            tomorrow.day,
            ReminderSchedule.notifyHour,
            i - 1,
          );
    for (var i = 1; i <= _count; i++) {
      final at = fireAt(i);
      await notifier.schedule(
        id: (test == _DebugTest.minutes ? -100 : -200) - i,
        fireAt: at,
        texts: (
          title: l10n.notificationTestTitle(i),
          body: l10n.notificationTestBody(time.format(at)),
        ),
        channel: channel,
        exact: exact,
      );
      // For comparing with the delivery time (G5); no user data.
      debugPrint(
        '[CarCare][G5] test $i scheduled for ${at.toIso8601String()} '
        '(${exact ? 'exact' : 'approximate'})',
      );
    }
    showResultSnackBar(
      messenger,
      key: const Key('reminders.debugScheduled'),
      message: l10n.remindersDebugScheduled(time.format(fireAt(1))),
      success: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_DebugTest>(
      key: const Key('reminders.debugMenu'),
      tooltip: l10n.remindersMoreActions,
      icon: const Icon(Icons.bug_report_outlined),
      onSelected: (test) => _run(context, test),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _DebugTest.now,
          child: Text(l10n.remindersDebugNotifyNow),
        ),
        PopupMenuItem(
          value: _DebugTest.minutes,
          child: Text(l10n.remindersDebugSchedule),
        ),
        PopupMenuItem(
          value: _DebugTest.nine,
          child: Text(l10n.remindersDebugScheduleNineAm),
        ),
        PopupMenuItem(
          value: _DebugTest.tap,
          child: Text(l10n.remindersDebugTapTest),
        ),
        PopupMenuItem(
          value: _DebugTest.clear,
          child: Text(l10n.remindersDebugClear),
        ),
      ],
    );
  }
}

enum _DebugTest { now, minutes, nine, tap, clear }

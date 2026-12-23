import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/appearance/language_button.dart';
import '../../../app/appearance/theme_mode_button.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/brand/car_care_logo.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../assistant/presentation/assistant_screen.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/widgets/account_menu_button.dart';
import '../../expenses/presentation/vehicle_records_overview.dart';
import '../../reminders/application/reminder_notification_sync.dart';
import '../../reminders/application/vehicle_reminder_backfill.dart';
import '../../reminders/domain/reminder_schedule.dart';
import '../../reminders/presentation/dashboard_reminders_card.dart';
import '../../reminders/presentation/reminder_details_screen.dart';
import '../../reminders/presentation/reminder_messages.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_details_screen.dart';
import '../../vehicles/presentation/vehicle_form_screen.dart';
import '../../vehicles/presentation/vehicle_list_screen.dart';
import '../../vehicles/presentation/vehicle_messages.dart';
import '../../vehicles/presentation/widgets/garage_status_views.dart';
import '../../../shared/widgets/result_snack_bar.dart';

/// SCR-02 – Dashboard (GAR-FR-04).
///
/// Shows the selected active vehicle with a selector when there are
/// several, or the empty state with "Add vehicle" (GAR-AC-01). The page is a
/// list of sections, so the empty state never blocks features that do not
/// need a vehicle (the AI Assistant card is always shown when the build
/// has an AI service, AI-FR-10). Below the selected vehicle: its reminders
/// (REM-FR-09), quick actions (refuel, expense, maintenance), this month's
/// expenses and fuel consumption.
///
/// While the user is signed in, it keeps the device's reminder
/// notifications in step with the reminders (REM-FR-03/04) and opens the
/// reminder of a tapped notification (REM-FR-05).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.authRepository,
    required this.services,
    required this.ownerId,
  });

  /// Used by the account menu to sign out (FR-004).
  final AuthRepository authRepository;
  final GarageServices services;

  /// The signed-in user's uid.
  final String ownerId;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final GarageController _garage = GarageController(
    repository: widget.services.repository,
    ownerId: widget.ownerId,
  )..start();

  /// Insurance and licence reminders for vehicles saved before Service
  /// Reminders existed (F6, REM-FR-01), checked whenever the list changes.
  late final VehicleReminderBackfill _reminderBackfill =
      VehicleReminderBackfill(widget.services.reminders);

  /// Reminder notifications on the device; `null` when this build has
  /// none.
  late final ReminderNotificationSync? _notificationSync =
      widget.services.notifications == null
      ? null
      : ReminderNotificationSync(
          reminders: widget.services.reminders,
          notifier: widget.services.notifications!,
          ownerId: widget.ownerId,
        );
  StreamSubscription<String>? _taps;
  AppLifecycleListener? _lifecycle;

  /// A tapped notification waiting for the vehicle list.
  String? _pendingPayload;

  @override
  void initState() {
    super.initState();
    _garage.addListener(_onGarageChanged);
    final notifier = widget.services.notifications;
    if (notifier != null) {
      _taps = notifier.taps.listen(_openNotification);
      unawaited(
        notifier.takeLaunchPayload().then((payload) {
          if (payload != null && mounted) _openNotification(payload);
        }),
      );
      // Times that passed while the app was in the background.
      _lifecycle = AppLifecycleListener(
        onResume: () => _notificationSync?.refresh(),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Notification texts follow the app's language.
    _notificationSync?.updateTexts(
      LocalizedReminderNotificationTexts(AppLocalizations.of(context)),
    );
  }

  void _onGarageChanged() {
    if (!_garage.hasLoaded) return;
    unawaited(_reminderBackfill.run(widget.ownerId, _garage.activeVehicles));
    _notificationSync?.updateVehicles(_garage.activeVehicles);
    final pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      _openNotification(pending);
    }
  }

  /// Opens the reminder of a tapped notification (REM-FR-05). A
  /// notification of another account, or of a vehicle that is no longer
  /// active (D11), opens nothing.
  void _openNotification(String payload) {
    final target = ReminderPayload.decode(payload);
    if (target == null || target.ownerId != widget.ownerId) return;
    if (!_garage.hasLoaded) {
      _pendingPayload = payload;
      return;
    }
    final vehicle = _garage.vehicleById(target.vehicleId);
    if (vehicle == null || !vehicle.isActive) {
      showResultSnackBar(
        ScaffoldMessenger.of(context),
        key: const Key('reminder.unavailableSnack'),
        message: AppLocalizations.of(context).reminderUnavailable,
      );
      return;
    }
    Navigator.of(context).push(
      ReminderDetailsScreen.route(
        garage: _garage,
        services: widget.services,
        vehicleId: vehicle.id,
        reminderId: target.reminderId,
      ),
    );
  }

  @override
  void dispose() {
    _garage.removeListener(_onGarageChanged);
    _taps?.cancel();
    _lifecycle?.dispose();
    _notificationSync?.dispose();
    _garage.dispose();
    // No image of this account stays in memory after sign-out.
    widget.services.images.clear();
    super.dispose();
  }

  Future<void> _addVehicle() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final savedId = await Navigator.of(context).push(
      VehicleFormScreen.route(
        services: widget.services,
        ownerId: widget.ownerId,
      ),
    );
    if (savedId == null) return;
    _garage.select(savedId);
    showResultSnackBar(
      messenger,
      key: const Key('vehicle.saved'),
      message: l10n.vehicleSaved,
    );
  }

  void _openList() => Navigator.of(
    context,
  ).push(VehicleListScreen.route(garage: _garage, services: widget.services));

  void _openAssistant() => Navigator.of(context)
      .push(AssistantScreen.route(garage: _garage, services: widget.services));

  void _openDetails(Vehicle vehicle) => Navigator.of(context).push(
    VehicleDetailsScreen.route(
      garage: _garage,
      services: widget.services,
      vehicleId: vehicle.id,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppColorTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.page,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CarSymbol(height: 20, bodyColor: tokens.logoForeground),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.dashboardTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('dashboard.myVehicles'),
            tooltip: l10n.dashboardMyVehicles,
            icon: const Icon(Icons.garage_outlined),
            onPressed: _openList,
          ),
          const LanguageButton(),
          const ThemeModeButton(),
          AccountMenuButton(
            repository: widget.authRepository,
            services: widget.services,
            ownerId: widget.ownerId,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _garage,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: _vehicleSection(context),
                ),
              ),
              // AI-FR-10: available with or without a vehicle.
              if (widget.services.assistant != null)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSpacing.maxContentWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.lg),
                      child: _AssistantEntry(onOpen: _openAssistant),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vehicleSection(BuildContext context) {
    if (_garage.isLoading) return const GarageLoadingView();
    final failure = _garage.failure;
    if (failure != null) {
      return GarageErrorView(failure: failure, onRetry: _garage.retry);
    }
    final selected = _garage.selectedVehicle;
    if (selected == null) {
      return _EmptyState(
        hasArchived: _garage.archivedVehicles.isNotEmpty,
        onAddVehicle: _addVehicle,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectedVehicle(
          vehicles: _garage.activeVehicles,
          selected: selected,
          onSelect: _garage.select,
          onOpenDetails: () => _openDetails(selected),
        ),
        // Overdue and upcoming reminders (REM-FR-09).
        DashboardRemindersCard(
          garage: _garage,
          services: widget.services,
          vehicle: selected,
        ),
        // Quick actions, this month's expenses and fuel consumption of the
        // selected vehicle (Maintenance Log, Fuel Log, Expenses).
        DashboardRecordsSection(
          garage: _garage,
          services: widget.services,
          vehicle: selected,
        ),
      ],
    );
  }
}

/// Entry to the AI Assistant (SCR-02 → SCR-10, AI-FR-10).
class _AssistantEntry extends StatelessWidget {
  const _AssistantEntry({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AppCard(
      key: const Key('dashboard.assistantCard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.dashboardAssistantTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.dashboardAssistantBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSecondaryButton(
            key: const Key('dashboard.assistant'),
            label: l10n.dashboardOpenAssistant,
            icon: Icons.chat_outlined,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

/// GAR-AC-01: no active vehicle yet.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasArchived, required this.onAddVehicle});

  final bool hasArchived;
  final VoidCallback onAddVehicle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      key: const Key('dashboard.emptyState'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: CarSymbol(
                height: 32,
                bodyColor: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            header: true,
            child: Text(
              hasArchived
                  ? l10n.dashboardNoActiveTitle
                  : l10n.dashboardEmptyTitle,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.dashboardEmptyBody,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          AppPrimaryButton(
            key: const Key('dashboard.addVehicle'),
            label: l10n.dashboardAddVehicle,
            icon: Icons.add,
            onPressed: onAddVehicle,
          ),
        ],
      ),
    );
  }
}

/// The selected vehicle's snapshot, with a selector when there are several
/// active vehicles (GAR-FR-04).
class _SelectedVehicle extends StatelessWidget {
  const _SelectedVehicle({
    required this.vehicles,
    required this.selected,
    required this.onSelect,
    required this.onOpenDetails,
  });

  final List<Vehicle> vehicles;
  final Vehicle selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = selected.details;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vehicles.length > 1) ...[
          // Rebuilt when the selection changes elsewhere (e.g. after adding
          // a vehicle), because the field only reads its initial value.
          KeyedSubtree(
            key: ValueKey(selected.id),
            child: DropdownButtonFormField<String>(
              key: const Key('dashboard.vehicleSelector'),
              initialValue: selected.id,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.dashboardSelectedVehicle,
              ),
              onChanged: (id) {
                if (id != null) onSelect(id);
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
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppCard(
          key: const Key('dashboard.selectedVehicle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  selected.displayName,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.vehicleSubtitle(selected),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _Fact(
                icon: Icons.speed,
                label: l10n.vehicleOdometerLabel,
                value: d.odometerKm == null
                    ? l10n.vehicleNotSpecified
                    : l10n.formatOdometer(d.odometerKm!),
              ),
              _Fact(
                icon: Icons.directions_car_outlined,
                label: l10n.vehicleTypeLabel,
                value: l10n.vehicleTypeName(d.vehicleType),
              ),
              if (d.powertrain != null)
                _Fact(
                  icon: Icons.settings_outlined,
                  label: l10n.vehiclePowertrainLabel,
                  value: l10n.powertrainName(d.powertrain!),
                ),
              if (d.batteryCapacityKwh != null)
                _Fact(
                  icon: Icons.battery_full,
                  label: l10n.vehicleBatteryLabel,
                  value: l10n.formatBatteryCapacity(d.batteryCapacityKwh!),
                ),
              _Fact(
                icon: Icons.verified_user_outlined,
                label: l10n.vehicleInsuranceExpiryLabel,
                value: d.insuranceExpiry == null
                    ? l10n.vehicleNotSpecified
                    : l10n.formatVehicleDate(d.insuranceExpiry!),
              ),
              _Fact(
                icon: Icons.badge_outlined,
                label: l10n.vehicleLicenseExpiryLabel,
                value: d.licenseExpiry == null
                    ? l10n.vehicleNotSpecified
                    : l10n.formatVehicleDate(d.licenseExpiry!),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppPrimaryButton(
                key: const Key('dashboard.vehicleDetails'),
                label: l10n.dashboardVehicleDetails,
                icon: Icons.chevron_right,
                onPressed: onOpenDetails,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 20, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                value,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/account/presentation/account_settings_screen.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/find_my_car/application/parking_account_cleanup.dart';
import '../../features/find_my_car/application/parking_controller.dart';
import '../../features/find_my_car/application/parking_notifications.dart';
import '../../features/find_my_car/domain/parking_notification.dart';
import '../../features/find_my_car/presentation/parking_details_screen.dart';
import '../../features/find_my_car/presentation/parking_texts.dart';
import '../../features/reminders/application/reminder_notification_sync.dart';
import '../../features/reminders/application/vehicle_reminder_backfill.dart';
import '../../features/reminders/domain/reminder_schedule.dart';
import '../../features/reminders/presentation/reminder_details_screen.dart';
import '../../features/reminders/presentation/reminder_messages.dart';
import '../../features/vehicles/application/garage_controller.dart';
import '../../features/vehicles/application/garage_services.dart';
import '../../features/vehicles/presentation/my_car_screen.dart';
import '../../features/vehicles/presentation/vehicle_form_screen.dart';
import '../../features/vehicles/presentation/vehicle_list_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/result_snack_bar.dart';
import 'add_record_sheet.dart';
import 'main_nav_bar.dart';
import 'services_screen.dart';
import '../motion.dart';

/// The signed-in app: the bottom bar and its four pages
/// (docs/architecture/navigation.md).
///
/// It owns the user's vehicles, so every page shows the same selected
/// vehicle. While the user is signed in, it also keeps the device's
/// reminder notifications in step with the reminders (REM-FR-03/04) and
/// opens the reminder of a tapped notification (REM-FR-05).
///
/// With Find My Car in this build, it owns the account's parking spot: one
/// [ParkingController] per signed-in account (the shell is rebuilt for
/// another account), shown on Home, and FMC-SCR-01 opened from Home or
/// from the parking reminder notification.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.authRepository,
    required this.services,
    required this.ownerId,
  });

  final AuthRepository authRepository;
  final GarageServices services;

  /// The signed-in user's uid.
  final String ownerId;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  MainTab _tab = MainTab.home;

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

  /// The parking reminder on this device; `null` without notifications
  /// or without Find My Car.
  ParkingNotifications? _parkingNotifications;

  /// The account's parking spot; `null` when this build has no Find My
  /// Car (Home is then unchanged).
  ParkingController? _parking;

  /// Find My Car's part of account deletion, stopping this session's
  /// controller and reminder first (FMC-FR-15).
  ParkingAccountCleanup? _parkingCleanup;

  /// FMC-SCR-01 is open: Home and a notification never open a second one.
  bool _parkingOpen = false;

  StreamSubscription<String>? _taps;
  AppLifecycleListener? _lifecycle;

  /// A tapped notification waiting for the vehicle list.
  String? _pendingPayload;

  @override
  void initState() {
    super.initState();
    _garage.addListener(_onGarageChanged);
    final notifier = widget.services.notifications;
    final findMyCar = widget.services.findMyCar;
    if (findMyCar != null) {
      _parkingNotifications = notifier == null
          ? null
          : ParkingNotifications(
              notifier: notifier,
              markers: findMyCar.markers,
            );
      // Its first server data also restores this device's reminder after
      // signing in again (FMC-FR-14, D8).
      _parking = ParkingController(
        ownerId: widget.ownerId,
        repository: findMyCar.repository,
        location: widget.services.garageFinder.location,
        notifications: _parkingNotifications,
      )..start();
      _parkingCleanup = ParkingAccountCleanup(
        repository: findMyCar.repository,
        markers: findMyCar.markers,
        controller: _parking,
        notifications: _parkingNotifications,
      );
    }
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
    _parkingNotifications?.updateTexts(
      LocalizedParkingNotificationTexts(AppLocalizations.of(context)),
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
    final parkingOwner = ParkingNotification.ownerOf(payload);
    if (parkingOwner != null) {
      // Another account's parking reminder opens nothing (FMC-FR-14).
      if (parkingOwner == widget.ownerId) _openParking(justSaved: false);
      return;
    }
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
        success: false,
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

  /// Opens FMC-SCR-01, from Home or from the parking reminder; once at a
  /// time.
  void _openParking({required bool justSaved}) {
    final parking = _parking;
    if (parking == null || _parkingOpen || !mounted) return;
    _parkingOpen = true;
    unawaited(
      Navigator.of(context)
          .push(
            ParkingDetailsScreen.route(
              parking: parking,
              location: widget.services.garageFinder.location,
              links: widget.services.garageFinder.links,
              justSaved: justSaved,
            ),
          )
          .whenComplete(() => _parkingOpen = false),
    );
  }

  @override
  void dispose() {
    _garage.removeListener(_onGarageChanged);
    // Nothing queued schedules a reminder after sign-out; the device's
    // marker stays for the same account (FMC-FR-14).
    _parkingNotifications?.close();
    _parking?.dispose();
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

  void _openGarage() => Navigator.of(
    context,
  ).push(VehicleListScreen.route(garage: _garage, services: widget.services));

  void _select(MainTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) => PopScope(
    // Back returns to Home first, and leaves the app from Home.
    canPop: _tab == MainTab.home,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _select(MainTab.home);
    },
    child: Scaffold(
      body: ContentFade(
        phase: _tab,
        child: IndexedStack(
          index: _tab.index,
          children: [
            DashboardScreen(
              garage: _garage,
              services: widget.services,
              onAddVehicle: _addVehicle,
              onOpenGarage: _openGarage,
              parking: _parking,
              onOpenParking: _parking == null ? null : _openParking,
            ),
            MyCarScreen(
              garage: _garage,
              services: widget.services,
              onAddVehicle: _addVehicle,
              onOpenGarage: _openGarage,
            ),
            ServicesScreen(garage: _garage, services: widget.services),
            // Built on each visit, so the tariff and the notification
            // permission are always current.
            if (_tab == MainTab.account)
              AccountSettingsScreen(
                repository: widget.authRepository,
                services: widget.services,
                ownerId: widget.ownerId,
                parkingCleanup: _parkingCleanup,
              )
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: MainNavBar(
        current: _tab,
        onSelect: _select,
        onAdd: () => showAddRecordSheet(
          context,
          garage: _garage,
          services: widget.services,
          onAddVehicle: _addVehicle,
        ),
      ),
    ),
  );
}

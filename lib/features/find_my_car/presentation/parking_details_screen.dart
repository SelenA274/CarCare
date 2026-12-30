import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/location/device_location.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../application/parking_controller.dart';
import '../domain/parking_spot.dart';
import 'parking_edit_sheet.dart';
import 'parking_location_sheet.dart';
import 'parking_map.dart';
import 'parking_texts.dart';
import 'parking_widgets.dart';

/// Where the user's own location stands on FMC-SCR-01.
enum _You { checking, explain, denied, off, locating, timedOut, found }

/// FMC-SCR-01 "Where I parked" (FMC-FR-03, FR-05 to FR-13).
///
/// Shows the server's spot only (FMC-FR-11): the map with the car and the
/// user, then one card with the time left, the straight-line distance, the
/// note, the end time and the reminder. Below it: walking directions (with a
/// location), "Found" and "Parked somewhere new". The pencil opens the note,
/// end time and reminder for editing ([showParkingEditSheet]). A note-only
/// spot has no map, distance or directions (FMC-AC-16).
class ParkingDetailsScreen extends StatefulWidget {
  const ParkingDetailsScreen({
    super.key,
    required this.parking,
    required this.location,
    required this.links,
    this.justSaved = false,
    this.clock,
    this.tileProvider,
    this.locationTimeout = locationReadTimeout,
  });

  final ParkingController parking;

  /// Reads the user's own location for the map and the distance.
  final DeviceLocation location;
  final LinkOpener links;

  /// Opened right after a new spot was saved: confirms it (FMC §8.3).
  final bool justSaved;

  final DateTime Function()? clock;
  final TileProvider? tileProvider;
  final Duration locationTimeout;

  static Route<void> route({
    required ParkingController parking,
    required DeviceLocation location,
    required LinkOpener links,
    bool justSaved = false,
  }) => MaterialPageRoute(
    builder: (_) => ParkingDetailsScreen(
      parking: parking,
      location: location,
      links: links,
      justSaved: justSaved,
    ),
  );

  /// Google Maps walking directions to [car] (FMC-FR-10): the app when
  /// installed, otherwise the browser; no API key.
  static Uri walkingRoute(GeoPoint car) =>
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${car.latitude},${car.longitude}',
        'travelmode': 'walking',
      });

  @override
  State<ParkingDetailsScreen> createState() => _ParkingDetailsScreenState();
}

class _ParkingDetailsScreenState extends State<ParkingDetailsScreen>
    with WidgetsBindingObserver {
  ParkingController get _parking => widget.parking;
  DateTime _now() => (widget.clock ?? DateTime.now)();

  // ------------------------------------------------- the user's location

  _You _you = _You.checking;
  LocationAccess _access = LocationAccess.denied;
  GeoPoint? _here;
  int _youRequest = 0;

  /// The user's location is read only for a spot with a location: a
  /// note-only spot has nothing to measure to (FMC-AC-16).
  bool _youStarted = false;

  // ------------------------------------------------------------- editing

  /// What the user is changing; kept while the sheet is closed.
  final ParkingEditDraft _draft = ParkingEditDraft();
  bool _editOpen = false;

  /// Whether the reminder last chosen will be shown.
  ParkingReminderDelivery _delivery = ParkingReminderDelivery.none;

  // ------------------------------------------------------------- actions

  /// Why "Found" or "Parked somewhere new" did not complete.
  String? _actionError;
  String? _linkMessage;

  /// A local action is running (navigation, replacing).
  bool _working = false;

  /// The question before "Found" is open.
  bool _confirming = false;

  // ------------------------------------------------------------ messages

  /// Messages are shown in the app bar's row, next to the back button, so
  /// they cover neither the parking nor the actions. A message taller than
  /// the row moves the page down by this much while it is shown.
  double _messageOverflow = 0;
  int _messages = 0;

  /// "Changes saved", shown as a pill under the title; `null` when it is not.
  String? _success;
  int _successes = 0;

  /// The pill's top below the status bar: right under the title's text.
  static const double _successTop = kToolbarHeight - 10;

  static const double _messageMargin = AppSpacing.xs;

  /// The space kept free for the back button.
  static const double _backWidth = kToolbarHeight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _parking.addListener(_onParking);
    _draft.sync(_parking.spot);
    _startYou();
    if (widget.justSaved) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _snack(
          const Key('parking.saved'),
          AppLocalizations.of(context).parkingSaved,
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _parking.removeListener(_onParking);
    _youRequest++;
    _draft.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_youStarted) return;
    // Back from the settings: the location may be allowed or on now.
    if (_you == _You.denied || _you == _You.off) {
      unawaited(_readYou(ask: false));
    }
  }

  void _onParking() {
    if (!mounted) return;
    if (_parking.confirmedLate != null) {
      _parking.acknowledgeLate();
      _snack(
        const Key('parking.savedLate'),
        AppLocalizations.of(context).parkingSavedLate,
      );
    }
    _draft.sync(_parking.spot);
    _startYou();
    setState(() {});
  }

  void _startYou() {
    if (_youStarted || !(_parking.spot?.hasLocation ?? false)) return;
    _youStarted = true;
    unawaited(_readYou(ask: false));
  }

  bool get _busy => _parking.isBusy || _working || _draft.isSaving;

  void _snack(Key key, String message, {bool success = true}) {
    if (!mounted) return;
    _success = null; // one message at a time
    final shown = ++_messages;
    final height = _messageHeight(message);
    const room = kToolbarHeight - _messageMargin;
    setState(() => _messageOverflow = math.max(0, height - room));
    final controller = showResultSnackBar(
      ScaffoldMessenger.of(context),
      key: key,
      message: message,
      success: success,
    );
    unawaited(
      controller.closed.then((_) {
        // Not when a newer message replaced this one.
        if (mounted && shown == _messages) {
          setState(() => _messageOverflow = 0);
        }
      }),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    AppHaptics.success();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() {
      _success = message;
      _successes++;
    });
  }

  /// The height of a floating snack bar with [message]: its text with the
  /// Material padding around it (16 at the sides, 14 above and below).
  double _messageHeight(String message) {
    final painter =
        TextPainter(
          text: TextSpan(
            text: message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.localeOf(context),
        )..layout(
          maxWidth: math.max(
            0,
            MediaQuery.sizeOf(context).width -
                _backWidth -
                AppSpacing.lg -
                2 * 16,
          ),
        );
    final height = painter.height + 2 * 14;
    painter.dispose();
    return height;
  }

  // ------------------------------------------------- the user's location

  /// Reads the user's location; never shows one that was not read.
  Future<void> _readYou({required bool ask}) async {
    final request = ++_youRequest;
    setState(() => _you = _You.checking);
    final access = ask
        ? await widget.location.requestAccess()
        : await widget.location.access();
    if (!mounted || request != _youRequest) return;
    _access = access;
    switch (access) {
      case LocationAccess.denied:
        return setState(() => _you = ask ? _You.denied : _You.explain);
      case LocationAccess.deniedForever:
        return setState(() => _you = _You.denied);
      case LocationAccess.servicesOff:
        return setState(() => _you = _You.off);
      case LocationAccess.granted:
    }
    setState(() => _you = _You.locating);
    try {
      final fix = await widget.location.currentPrecise(
        timeout: widget.locationTimeout,
      );
      if (!mounted || request != _youRequest) return;
      setState(() {
        _here = fix.point;
        _you = _You.found;
      });
    } on Object catch (_) {
      if (mounted && request == _youRequest) {
        setState(() => _you = _You.timedOut);
      }
    }
  }

  // ------------------------------------------------------------- editing

  Future<void> _edit() async {
    if (_busy || _editOpen) return;
    _editOpen = true;
    await showParkingEditSheet(
      context,
      parking: _parking,
      draft: _draft,
      onSave: _saveChanges,
      clock: _now,
    );
    _editOpen = false;
  }

  /// Saves the draft; whether the server confirmed it.
  Future<bool> _saveChanges() async {
    final spot = _parking.spot;
    if (spot == null || _busy) return false;
    final l10n = AppLocalizations.of(context);
    final endTime = _draft.endTime;
    final reminder = endTime == null ? null : _draft.reminder;
    final newReminder =
        reminder != null &&
        (reminder != spot.reminderMinutes || endTime != spot.endTime);
    _draft.saveStarted();
    setState(() => _delivery = ParkingReminderDelivery.none);
    try {
      if (newReminder) await _parking.prepareReminder();
      final result = await _parking.edit(
        note: _draft.note.text,
        endTime: endTime,
        reminderMinutes: reminder,
      );
      if (!mounted) return false;
      switch (result.outcome) {
        case ParkingOutcome.saved:
          _draft.saved(spot);
          setState(() => _delivery = result.reminder);
          _showSuccess(l10n.parkingChangesSaved);
        case ParkingOutcome.invalid:
          _draft.rejected(result.errors);
        case ParkingOutcome.failed:
          _draft.failed(result.failure);
          // The sheet shows it; without the sheet it is said here.
          if (result.failure case final failure? when !_editOpen) {
            _snack(
              const Key('parking.editFailed'),
              l10n.parkingChangesFailed(l10n.dataFailureMessage(failure)),
              success: false,
            );
          }
        case ParkingOutcome.busy:
      }
      return result.isSaved;
    } finally {
      if (mounted) {
        _draft.saveEnded();
        setState(() {});
      }
    }
  }

  // ------------------------------------------------------------- actions

  Future<void> _navigate(GeoPoint car) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _working = true;
      _linkMessage = null;
    });
    try {
      final result = await widget.links.openWeb(
        ParkingDetailsScreen.walkingRoute(car),
      );
      if (!mounted) return;
      setState(() => _linkMessage = l10n.parkingNavigateError(result));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _found() async {
    final spot = _parking.spot;
    if (_busy || _confirming || spot == null) return;
    _confirming = true;
    final confirmed = await confirmParkingFound(context);
    _confirming = false;
    // Not a spot saved on another device while the question was open.
    if (!confirmed || !mounted || _parking.spot?.savedAt != spot.savedAt) {
      return;
    }
    setState(() => _actionError = null);
    final result = await _parking.found();
    if (!mounted) return;
    if (result.isSaved) {
      unawaited(Navigator.of(context).maybePop());
    } else if (result.failure case final failure?) {
      final l10n = AppLocalizations.of(context);
      setState(
        () => _actionError = l10n.parkingFoundFailed(
          l10n.dataFailureMessage(failure),
        ),
      );
    }
  }

  Future<void> _parkedElsewhere() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.parkingReplaceTitle),
        content: Text(l10n.parkingReplaceBody),
        actions: [
          TextButton(
            key: const Key('parking.replaceCancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('parking.replaceConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.parkingReplaceConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _working = true;
      _actionError = null;
    });
    var saved = false;
    try {
      await _parking.locate();
      if (!mounted) return;
      if (_parking.phase == ParkingLocationPhase.located) {
        final result = await _parking.saveHere();
        saved = result.isSaved;
        if (result.failure case final failure? when !saved) {
          setState(
            () => _actionError = l10n.parkingSaveFailed(
              l10n.dataFailureMessage(failure),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
    if (!mounted) return;
    if (!saved && _parking.phase != ParkingLocationPhase.located) {
      saved = await showParkingLocationSheet(context, parking: _parking);
    }
    if (saved && mounted) {
      // The user is where the car was just saved: the distance is from that
      // reading, not from the one taken when the screen was opened. Without
      // one, the location is read again once the new spot arrives.
      final fix = _parking.fix;
      _youRequest++;
      setState(() {
        _here = fix?.point;
        _you = fix == null ? _You.checking : _You.found;
        _youStarted = fix != null;
      });
      _parking.resetLocation();
      _draft
        ..discard() // filled from the new spot
        ..sync(_parking.spot);
      _snack(
        const Key('parking.saved'),
        AppLocalizations.of(context).parkingSaved,
      );
    }
  }

  // ---------------------------------------------------------------- build

  /// The map's part of the height below the app bar.
  static const double _mapShare = 0.45;
  static const double _minMapHeight = 200;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    // From the bottom of the screen up to the app bar's row.
    final belowBar =
        media.size.height -
        media.viewPadding.vertical -
        kToolbarHeight +
        _messageMargin -
        _messageOverflow;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Theme(
      data: theme.copyWith(
        snackBarTheme: theme.snackBarTheme.copyWith(
          behavior: SnackBarBehavior.floating,
          insetPadding: EdgeInsets.only(
            left: isRtl ? AppSpacing.lg : _backWidth,
            right: isRtl ? _backWidth : AppSpacing.lg,
            bottom: math.max(0, belowBar),
          ),
        ),
      ),
      child: Stack(
        children: [
          _page(context),
          if (_success case final message?)
            PositionedDirectional(
              top: media.viewPadding.top + _successTop,
              start: AppSpacing.lg,
              end: AppSpacing.lg,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: KeyedSubtree(
                  // A new message starts again.
                  key: ValueKey(_successes),
                  // As large as the title above it at most, so it stays small.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.34,
                    child: ParkingSuccessPill(
                      key: const Key('parking.changesSaved'),
                      message: message,
                      onClosed: () => setState(() => _success = null),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      // Only the sheet has a text field: the map keeps its size behind it.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(title: Text(l10n.parkingDetailsTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: _parking,
            builder: (context, _) => Padding(
              padding: EdgeInsets.only(top: _messageOverflow),
              child: ListView(
                key: const Key('parking.details'),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                children: [
                  ContentWidth(
                    child: ContentFade(
                      phase: _phase,
                      child: _body(
                        l10n,
                        math.max(
                          constraints.maxHeight * _mapShare - _messageOverflow,
                          _minMapHeight,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  ContentPhase get _phase => _parking.loadFailure != null
      ? ContentPhase.error
      : !_parking.isLoaded
      ? ContentPhase.loading
      : _parking.spot == null
      ? ContentPhase.empty
      : ContentPhase.content;

  Widget _body(AppLocalizations l10n, double mapHeight) {
    if (_parking.loadFailure case final failure?) {
      // Viewing needs a connection: nothing cached is shown (FMC-FR-11).
      return Column(
        key: const Key('parking.detailsLoadError'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MessageBanner.error(
            message: l10n.parkingLoadFailed(l10n.dataFailureMessage(failure)),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSecondaryButton(
            key: const Key('parking.detailsRetry'),
            icon: Icons.refresh,
            label: l10n.commonRetry,
            onPressed: _parking.retryLoad,
          ),
        ],
      );
    }
    if (!_parking.isLoaded) {
      return Padding(
        key: const Key('parking.detailsLoading'),
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.parkingLoading),
        ),
      );
    }
    final spot = _parking.spot;
    if (spot == null) {
      return MessageBanner.info(
        key: const Key('parking.gone'),
        message: l10n.parkingGone,
        icon: Icons.info_outline,
      );
    }
    final car = spot.location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (car != null) ...[
          ParkingMap(
            car: car,
            you: _you == _You.found ? _here : null,
            height: mapHeight,
            tileProvider: widget.tileProvider,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (spot.isApproximate) ...[
            OwnSemantics(
              child: MessageBanner.info(
                key: const Key('parking.approximate'),
                message: l10n.parkingApproximate,
                icon: Icons.gps_not_fixed,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        ParkingTicker(
          spot: spot,
          clock: _now,
          builder: (context, now) => _summary(l10n, spot, now),
        ),
        if (switch (_delivery) {
              ParkingReminderDelivery.notAllowed =>
                l10n.parkingReminderNotAllowed,
              ParkingReminderDelivery.unavailable =>
                l10n.parkingReminderUnavailable,
              _ => null,
            }
            case final message?) ...[
          const SizedBox(height: AppSpacing.sm),
          OwnSemantics(
            child: MessageBanner.info(
              key: const Key('parking.reminderNotice'),
              message: message,
              icon: Icons.notifications_off_outlined,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (car != null) ...[
          AppPrimaryButton(
            key: const Key('parking.navigate'),
            icon: Icons.directions_walk,
            label: l10n.parkingNavigate,
            onPressed: _busy ? null : () => _navigate(car),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_linkMessage case final message?) ...[
          OwnSemantics(
            child: MessageBanner.error(
              key: const Key('parking.linkMessage'),
              message: message,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_actionError case final message?) ...[
          OwnSemantics(
            child: MessageBanner.error(
              key: const Key('parking.actionError'),
              message: message,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        ParkingActionPair(
          first: AppSecondaryButton(
            key: const Key('parking.found'),
            icon: Icons.check_circle_outline,
            label: l10n.parkingFound,
            onPressed: _busy ? null : _found,
          ),
          second: AppSecondaryButton(
            key: const Key('parking.parkedElsewhere'),
            icon: Icons.local_parking,
            label: l10n.parkingParkedElsewhere,
            onPressed: _busy ? null : _parkedElsewhere,
          ),
        ),
      ],
    );
  }

  /// The user's location: the distance, or why it is not shown.
  Widget _youStatus(AppLocalizations l10n, GeoPoint car) {
    Widget info(Key key, String text, {Widget? action}) => Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.info(
          message: text,
          icon: Icons.location_disabled_outlined,
        ),
        if (action != null) ...[const SizedBox(height: AppSpacing.sm), action],
      ],
    );
    final settings = AppSecondaryButton(
      key: const Key('parking.youSettings'),
      icon: Icons.settings_outlined,
      label: l10n.parkingOpenSettings,
      onPressed: () => widget.location.openSettings(_access),
    );
    return switch (_you) {
      _You.checking || _You.locating => Row(
        key: const Key('parking.youLocating'),
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(l10n.parkingLocating)),
        ],
      ),
      _You.found => _distance(l10n, _here!.distanceTo(car)),
      _You.explain => info(
        const Key('parking.youExplain'),
        l10n.parkingYouExplain,
        action: AppSecondaryButton(
          key: const Key('parking.youAllow'),
          icon: Icons.my_location,
          label: l10n.parkingLocationAllow,
          onPressed: () => _readYou(ask: true),
        ),
      ),
      _You.denied => info(
        const Key('parking.youDenied'),
        l10n.parkingYouDenied,
        action: settings,
      ),
      _You.off => info(
        const Key('parking.youOff'),
        l10n.parkingYouOff,
        action: settings,
      ),
      _You.timedOut => info(
        const Key('parking.youTimeout'),
        l10n.parkingYouTimeout,
        action: AppSecondaryButton(
          key: const Key('parking.youRetry'),
          icon: Icons.refresh,
          label: l10n.commonRetry,
          onPressed: () => _readYou(ask: false),
        ),
      ),
    };
  }

  Widget _distance(AppLocalizations l10n, double meters) {
    final theme = Theme.of(context);
    final distance = l10n.parkingDistanceText(meters);
    return Row(
      key: const Key('parking.distance'),
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.directions_walk,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: EmphasisedValueText(
            text: l10n.parkingDistance(distance),
            value: distance,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            valueStyle: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  /// The note and the time saved with the pencil, the time left, the
  /// distance, and the end time and reminder (FMC-FR-08, FR-09).
  Widget _summary(AppLocalizations l10n, ParkingSpot spot, DateTime now) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final end = spot.endTime;
    final reminderAt = spot.reminderAt;

    Widget fact(Key key, IconData icon, String label, String value) => Expanded(
      child: OwnSemantics(
        child: Row(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(icon, size: 20)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: muted),
                  Text(value, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return AppCard(
      key: const Key('parking.summary'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: OwnSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spot.note ?? l10n.parkingCardTitle,
                        key: spot.note == null
                            ? null
                            : const Key('parking.summaryNote'),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        l10n.parkingSavedAt(
                          l10n.parkingDateTime(spot.savedAt, now),
                        ),
                        key: const Key('parking.savedAt'),
                        style: muted,
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                key: const Key('parking.edit'),
                icon: const Icon(Icons.edit_outlined),
                tooltip: l10n.parkingEditDetails,
                color: theme.colorScheme.primary,
                onPressed: _busy ? null : _edit,
              ),
            ],
          ),
          if (end != null) ...[
            const SizedBox(height: AppSpacing.xs),
            OwnSemantics(
              child: ParkingTimeStatus(
                spot: spot,
                now: now,
                keyPrefix: 'parking.summary',
              ),
            ),
          ],
          if (spot.location case final car?) ...[
            const SizedBox(height: AppSpacing.sm),
            OwnSemantics(
              child: ContentFade(phase: _you, child: _youStatus(l10n, car)),
            ),
          ],
          const Divider(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              fact(
                const Key('parking.factEnd'),
                Icons.schedule,
                l10n.parkingEndTimeLabel,
                end == null
                    ? l10n.parkingEndTimeNone
                    : l10n.parkingDateTime(end, now),
              ),
              const SizedBox(width: AppSpacing.md),
              fact(
                const Key('parking.factReminder'),
                Icons.notifications_none,
                l10n.parkingReminderTime,
                reminderAt == null
                    ? l10n.parkingReminderNone
                    : l10n.parkingDateTime(reminderAt, now),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

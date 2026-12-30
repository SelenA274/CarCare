import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/formatting/stored_length_formatter.dart';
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
import '../domain/parking_validators.dart';
import 'parking_location_sheet.dart';
import 'parking_map.dart';
import 'parking_texts.dart';

/// Where the user's own location stands on FMC-SCR-01.
enum _You { checking, explain, denied, off, locating, timedOut, found }

/// FMC-SCR-01 "Where I parked" (FMC-FR-03, FR-05 to FR-13).
///
/// Shows the server's spot only (FMC-FR-11): the map with the car and the
/// user, the straight-line distance, walking directions (with a location);
/// the time saved, the note and the end time; editing the note, end time
/// and reminder; "Found"; and "Parked somewhere new". A note-only spot has
/// no map, distance or directions (FMC-AC-16).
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

  // ---------------------------------------------------------------- form

  final TextEditingController _note = TextEditingController();
  DateTime? _endTime;
  int? _reminder;

  /// The spot the form was filled from; refilled when it changes and the
  /// user has not changed anything (their input is never replaced).
  ParkingSpot? _formOf;

  ParkingFieldError? _noteError;
  ParkingFieldError? _scheduleError;
  DataFailure? _editFailure;
  ParkingReminderDelivery _delivery = ParkingReminderDelivery.none;

  // ------------------------------------------------------------- actions

  /// Why "Found" or "Parked somewhere new" did not complete.
  String? _actionError;
  String? _linkMessage;

  /// A local action is running (navigation, replacing).
  bool _working = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _parking.addListener(_onParking);
    _fillForm(_parking.spot);
    _startYou();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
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
    _tick?.cancel();
    _note.dispose();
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
    final spot = _parking.spot;
    // Refilled unless the user changed it; input for a spot that was
    // replaced (another time saved) no longer applies to anything.
    if (spot != _formOf && (!_isDirty || spot?.savedAt != _formOf?.savedAt)) {
      _fillForm(spot);
    }
    _startYou();
    setState(() {});
  }

  void _startYou() {
    if (_youStarted || !(_parking.spot?.hasLocation ?? false)) return;
    _youStarted = true;
    unawaited(_readYou(ask: false));
  }

  void _fillForm(ParkingSpot? spot) {
    _formOf = spot;
    _note.text = spot?.note ?? '';
    _endTime = spot?.endTime;
    _reminder = spot?.reminderMinutes;
    _noteError = null;
    _scheduleError = null;
  }

  bool get _isDirty {
    final spot = _formOf;
    if (spot == null) return false;
    return ParkingValidators.normalizeNote(_note.text) != spot.note ||
        _endTime != spot.endTime ||
        _reminder != spot.reminderMinutes;
  }

  bool get _busy => _parking.isBusy || _working;

  void _snack(Key key, String message, {bool success = true}) {
    if (!mounted) return;
    showResultSnackBar(
      ScaffoldMessenger.of(context),
      key: key,
      message: message,
      success: success,
    );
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

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = _now();
    final current = _endTime ?? _defaultEnd(now);
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today,
      // The PRD sets no limit; the picker needs one.
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    _setEnd(
      DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final current = _endTime ?? _defaultEnd(_now());
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null || !mounted) return;
    _setEnd(
      DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  /// An hour from now, to the next 5 minutes.
  static DateTime _defaultEnd(DateTime now) {
    final later = now.add(const Duration(hours: 1));
    final minute = (later.minute / 5).ceil() * 5;
    return DateTime(later.year, later.month, later.day, later.hour, minute);
  }

  void _setEnd(DateTime end) => setState(() {
    final first = _endTime == null;
    _endTime = end;
    // 15 minutes is preselected while still ahead (FMC-FR-06, D4).
    if (first && _reminder == null) {
      _reminder = ParkingReminder.defaultFor(end, now: _now());
    }
    _scheduleError = null;
    _editFailure = null;
  });

  void _removeEnd() => setState(() {
    _endTime = null;
    _reminder = null;
    _scheduleError = null;
    _editFailure = null;
  });

  Future<void> _saveChanges() async {
    final spot = _parking.spot;
    if (spot == null || _busy) return;
    final newReminder =
        _reminder != null &&
        (_reminder != spot.reminderMinutes || _endTime != spot.endTime);
    setState(() {
      _editFailure = null;
      _delivery = ParkingReminderDelivery.none;
      _working = true;
    });
    try {
      if (newReminder) await _parking.prepareReminder();
      final result = await _parking.edit(
        note: _note.text,
        endTime: _endTime,
        reminderMinutes: _endTime == null ? null : _reminder,
      );
      if (!mounted) return;
      switch (result.outcome) {
        case ParkingOutcome.saved:
          _snack(
            const Key('parking.changesSaved'),
            AppLocalizations.of(context).parkingChangesSaved,
          );
          setState(() {
            _delivery = result.reminder;
            // The server's data refills the form when it arrives.
            _formOf = ParkingSpot(
              savedAt: spot.savedAt,
              location: spot.location,
              accuracyMeters: spot.accuracyMeters,
              note: ParkingValidators.normalizeNote(_note.text),
              endTime: _endTime,
              reminderMinutes: _endTime == null ? null : _reminder,
            );
          });
        case ParkingOutcome.invalid:
          setState(() {
            _noteError = result.errors
                .where(
                  (e) =>
                      e == ParkingFieldError.noteRequired ||
                      e == ParkingFieldError.noteTooLong,
                )
                .firstOrNull;
            _scheduleError = result.errors
                .where(
                  (e) =>
                      e == ParkingFieldError.endTimeInPast ||
                      e == ParkingFieldError.reminderPassed,
                )
                .firstOrNull;
          });
        case ParkingOutcome.failed:
          // Nothing changed; the form keeps the input (FMC-FR-11).
          setState(() => _editFailure = result.failure);
        case ParkingOutcome.busy:
      }
    } finally {
      if (mounted) setState(() => _working = false);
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
      setState(
        () => _linkMessage = switch (result) {
          LinkResult.opened => null,
          LinkResult.offline => l10n.parkingNavigateOffline,
          LinkResult.failed => l10n.parkingNavigateFailed,
        },
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _found() async {
    if (_busy) return;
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
      _formOf = null; // filled from the new spot when it arrives
      _snack(
        const Key('parking.saved'),
        AppLocalizations.of(context).parkingSaved,
      );
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.parkingDetailsTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _parking,
          builder: (context, _) => ListView(
            key: const Key('parking.details'),
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [ContentWidth(child: _body(context, l10n))],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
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
    final now = _now();
    final car = spot.location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (car != null) ...[
          ParkingMap(
            car: car,
            you: _you == _You.found ? _here : null,
            tileProvider: widget.tileProvider,
          ),
          const SizedBox(height: AppSpacing.md),
          if (spot.isApproximate) ...[
            _own(
              MessageBanner.info(
                key: const Key('parking.approximate'),
                message: l10n.parkingApproximate,
                icon: Icons.gps_not_fixed,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          _own(_youStatus(l10n, car)),
          const SizedBox(height: AppSpacing.md),
          AppPrimaryButton(
            key: const Key('parking.navigate'),
            icon: Icons.directions_walk,
            label: l10n.parkingNavigate,
            onPressed: _busy ? null : () => _navigate(car),
          ),
          if (_linkMessage case final message?) ...[
            const SizedBox(height: AppSpacing.sm),
            _own(
              MessageBanner.error(
                key: const Key('parking.linkMessage'),
                message: message,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
        ],
        _summary(l10n, spot, now),
        const SizedBox(height: AppSpacing.xl),
        _form(l10n, spot, now),
        const SizedBox(height: AppSpacing.xl),
        if (_actionError case final message?) ...[
          _own(
            MessageBanner.error(
              key: const Key('parking.actionError'),
              message: message,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppPrimaryButton(
          key: const Key('parking.found'),
          icon: Icons.check_circle_outline,
          label: l10n.parkingFound,
          isLoading: _parking.isBusy && !_working,
          loadingSemanticsLabel: l10n.parkingSaving,
          onPressed: _busy ? null : _found,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppSecondaryButton(
          key: const Key('parking.parkedElsewhere'),
          icon: Icons.local_parking,
          label: l10n.parkingParkedElsewhere,
          onPressed: _busy ? null : _parkedElsewhere,
        ),
      ],
    );
  }

  /// Its own accessibility node: on this long scrolling page, text that is
  /// not inside one is merged into a neighbour (found with TalkBack on
  /// Android: the distance and the headings were read as the note field).
  static Widget _own(Widget child) => Semantics(container: true, child: child);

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
      _You.found => Row(
        key: const Key('parking.distance'),
        children: [
          const ExcludeSemantics(child: Icon(Icons.straighten)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              l10n.parkingDistance(
                l10n.parkingDistanceText(_here!.distanceTo(car)),
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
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

  /// The time saved, the note and the end time (FMC-FR-08, FR-09).
  Widget _summary(AppLocalizations l10n, ParkingSpot spot, DateTime now) {
    final theme = Theme.of(context);
    final end = spot.endTime;
    return AppCard(
      key: const Key('parking.summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.parkingSavedAt(l10n.parkingDateTime(spot.savedAt, now)),
            key: const Key('parking.savedAt'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (spot.note case final note?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              note,
              key: const Key('parking.summaryNote'),
              style: theme.textTheme.titleMedium,
            ),
          ],
          if (end != null) ...[
            const SizedBox(height: AppSpacing.sm),
            if (spot.hasEnded(now))
              Row(
                key: const Key('parking.summaryEnded'),
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.timer_off_outlined,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.parkingTimeEnded,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            else
              Text(
                '${l10n.parkingTimeLeft(l10n.parkingDuration(end.difference(now)))}'
                ' · ${l10n.parkingEndTime(end, now)}',
                key: const Key('parking.summaryTimeLeft'),
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ],
      ),
    );
  }

  /// Editing the note, the end time and the reminder (FMC-FR-05 to FR-07).
  Widget _form(AppLocalizations l10n, ParkingSpot spot, DateTime now) {
    final theme = Theme.of(context);
    final end = _endTime;
    final available = end == null
        ? const <int>[]
        : ParkingReminder.available(end, now: now);
    final busy = _busy;
    return Column(
      key: const Key('parking.form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            l10n.parkingDetailsSection,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _own(
          TextField(
            key: const Key('parking.editNote'),
            controller: _note,
            enabled: !busy,
            // Input past 100 units is not accepted (FMC-AC-08), counted as
            // the server counts it, without splitting a character.
            inputFormatters: const [
              StoredLengthLimitFormatter(ParkingValidators.maxNoteLength),
            ],
            buildCounter: storedLengthCounter(
              _note,
              ParkingValidators.maxNoteLength,
            ),
            onChanged: (_) => setState(() {
              _noteError = null;
              _editFailure = null;
            }),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.parkingNoteLabel,
              hintText: l10n.parkingNoteHint,
              errorText: l10n.parkingNoteError(_noteError),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        // The label and the value are read together.
        _own(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.parkingEndTimeLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                end == null
                    ? l10n.parkingEndTimeNone
                    : l10n.parkingDateTime(end, now),
                key: const Key('parking.endTimeValue'),
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
        if (l10n.parkingScheduleError(_scheduleError) case final error?) ...[
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              error,
              key: const Key('parking.scheduleError'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (end == null)
          AppSecondaryButton(
            key: const Key('parking.setEndTime'),
            icon: Icons.schedule,
            label: l10n.parkingSetEndTime,
            onPressed: busy ? null : _pickTime,
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                key: const Key('parking.endDate'),
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(l10n.parkingEndDate),
                onPressed: busy ? null : _pickDate,
              ),
              OutlinedButton.icon(
                key: const Key('parking.endHour'),
                icon: const Icon(Icons.schedule),
                label: Text(l10n.parkingEndHour),
                onPressed: busy ? null : _pickTime,
              ),
              TextButton.icon(
                key: const Key('parking.removeEndTime'),
                icon: const Icon(Icons.close),
                label: Text(l10n.parkingRemoveEndTime),
                onPressed: busy ? null : _removeEnd,
              ),
            ],
          ),
        if (end != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _own(
            Text(l10n.parkingReminderLabel, style: theme.textTheme.labelLarge),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                key: const Key('parking.reminder.none'),
                label: Text(l10n.parkingReminderNone),
                selected: _reminder == null,
                onSelected: busy
                    ? null
                    : (_) => setState(() {
                        _reminder = null;
                        _scheduleError = null;
                      }),
              ),
              for (final minutes in ParkingReminder.options)
                ChoiceChip(
                  key: Key('parking.reminder.$minutes'),
                  label: Text(l10n.parkingReminderOption(minutes)),
                  selected: _reminder == minutes,
                  // A reminder already due can't be chosen (FMC-FR-06).
                  onSelected: busy || !available.contains(minutes)
                      ? null
                      : (_) => setState(() {
                          _reminder = minutes;
                          _scheduleError = null;
                        }),
                ),
            ],
          ),
          if (available.length < ParkingReminder.options.length) ...[
            const SizedBox(height: AppSpacing.xs),
            _own(
              Text(
                l10n.parkingReminderPassedHint,
                key: const Key('parking.reminderPassedHint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
        if (_editFailure case final failure?) ...[
          const SizedBox(height: AppSpacing.lg),
          _own(
            MessageBanner.error(
              key: const Key('parking.editError'),
              message: l10n.parkingChangesFailed(
                l10n.dataFailureMessage(failure),
              ),
            ),
          ),
        ],
        if (switch (_delivery) {
              ParkingReminderDelivery.notAllowed =>
                l10n.parkingReminderNotAllowed,
              ParkingReminderDelivery.unavailable =>
                l10n.parkingReminderUnavailable,
              _ => null,
            }
            case final message?) ...[
          const SizedBox(height: AppSpacing.lg),
          _own(
            MessageBanner.info(
              key: const Key('parking.reminderNotice'),
              message: message,
              icon: Icons.notifications_off_outlined,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          key: const Key('parking.saveChanges'),
          icon: Icons.save_outlined,
          label: l10n.parkingSaveChanges,
          isLoading: _working && _parking.isBusy,
          loadingSemanticsLabel: l10n.parkingSaving,
          onPressed: busy || !_isDirty ? null : _saveChanges,
        ),
      ],
    );
  }
}

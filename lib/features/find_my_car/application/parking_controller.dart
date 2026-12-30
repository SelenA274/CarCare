import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/location/device_location.dart';
import '../../reminders/application/reminder_notifier.dart';
import '../domain/parking_repository.dart';
import '../domain/parking_spot.dart';
import '../domain/parking_validators.dart';
import 'parking_notifications.dart';

/// Reading the location for "Parked here" (FMC-FR-02 to FR-04).
enum ParkingLocationPhase {
  /// Not reading.
  idle,

  /// Checking the permission.
  checking,

  /// Not allowed yet: explain why, then the system asks (PRD §9.3).
  explain,

  /// Declined: explain, link to the settings, or save a note only.
  blocked,

  /// Location is off for the whole device: settings, or a note only.
  servicesOff,

  /// Reading, for up to [locationReadTimeout].
  locating,

  /// No location within 15 s: retry, or a note only (FMC-FR-04).
  timedOut,

  /// Read; [ParkingController.fix] is set.
  located,
}

/// What a save, an edit or "Found" did.
enum ParkingOutcome {
  /// Confirmed by the server (or already shown by the server's live data).
  saved,

  /// A field is invalid; nothing was sent ([ParkingResult.errors]).
  invalid,

  /// Not saved, or not confirmed ([ParkingResult.failure]). The input is
  /// kept ([ParkingController.failedInput]) for a retry.
  failed,

  /// Another operation is still running; this one was ignored.
  busy,
}

/// Whether the reminder will be shown on this device (FMC-FR-07).
enum ParkingReminderDelivery {
  /// No reminder selected, or it did not change.
  none,

  /// It will be shown.
  scheduled,

  /// Notifications are not allowed: the end time is saved, the reminder
  /// will not be shown, and the user is told.
  notAllowed,

  /// Notifications are not available on this device or build.
  unavailable,
}

@immutable
class ParkingResult {
  const ParkingResult._(
    this.outcome, {
    this.errors = const [],
    this.failure,
    this.reminder = ParkingReminderDelivery.none,
  });

  const ParkingResult.saved([
    ParkingReminderDelivery reminder = ParkingReminderDelivery.none,
  ]) : this._(ParkingOutcome.saved, reminder: reminder);

  const ParkingResult.invalid(List<ParkingFieldError> errors)
    : this._(ParkingOutcome.invalid, errors: errors);

  const ParkingResult.failed(DataFailure failure)
    : this._(ParkingOutcome.failed, failure: failure);

  static const ParkingResult busy = ParkingResult._(ParkingOutcome.busy);

  final ParkingOutcome outcome;
  final List<ParkingFieldError> errors;
  final DataFailure? failure;
  final ParkingReminderDelivery reminder;

  bool get isSaved => outcome == ParkingOutcome.saved;
}

/// Which change an attempt made.
enum ParkingChange { save, edit, found }

/// An attempted change and what the server's data looks like once it was
/// applied.
@immutable
class _Attempt {
  const _Attempt(
    this.change,
    this.spot, {
    this.previousSavedAt,
    this.movesReminder = false,
  });

  final ParkingChange change;

  /// Whether the user chose the end time or reminder in this change, so
  /// the reminder moves to this device (FMC-FR-07).
  final bool movesReminder;

  /// The spot as sent; for "Found", the spot removed.
  final ParkingSpot spot;

  /// For a new spot: the spot it replaces, if any.
  final DateTime? previousSavedAt;

  /// Whether [live], as the server confirmed it, shows this change.
  bool isShownBy(ParkingSpot? live) => switch (change) {
    ParkingChange.found => live == null || live.savedAt != spot.savedAt,
    ParkingChange.edit =>
      live != null && live.savedAt == spot.savedAt && _sameDetails(live, spot),
    ParkingChange.save =>
      live != null &&
          live.savedAt != previousSavedAt &&
          sameContent(live, spot),
  };

  /// The same change with the same input; a new spot's time saved is not
  /// compared (it is the server's).
  bool isSameAs(_Attempt other) =>
      change == other.change &&
      (change == ParkingChange.save
          ? sameContent(spot, other.spot)
          : spot == other.spot);

  static bool sameContent(ParkingSpot a, ParkingSpot b) =>
      a.location?.latitude == b.location?.latitude &&
      a.location?.longitude == b.location?.longitude &&
      a.accuracyMeters == b.accuracyMeters &&
      _sameDetails(a, b);

  static bool _sameDetails(ParkingSpot a, ParkingSpot b) =>
      a.note == b.note &&
      a.endTime == b.endTime &&
      a.reminderMinutes == b.reminderMinutes;
}

/// The signed-in user's parking spot (Find My Car): the live spot, reading
/// the location, and saving, editing, replacing and removing it.
///
/// The spot shown is always the server's ([ParkingRepository.watchSpot]);
/// a save never changes it locally. Only one change runs at a time
/// (FMC-FR-02: a double tap saves once).
///
/// A change that failed without the server's answer (network, unknown) may
/// still have been applied (a late commit). It is kept as uncertain: when
/// the server's data later shows it, it counts as saved
/// ([confirmedLate]); a retry first checks the server's data, so a change
/// already applied is not sent again. Success is never reported without
/// the server's confirmation.
class ParkingController extends ChangeNotifier {
  ParkingController({
    required this.ownerId,
    required this._repository,
    required this._location,
    this._notifications,
    DateTime Function()? clock,
    this.locationTimeout = locationReadTimeout,
  }) : _clock = clock ?? DateTime.now;

  final String ownerId;
  final ParkingRepository _repository;
  final DeviceLocation _location;
  final ParkingNotifications? _notifications;
  final DateTime Function() _clock;

  /// FMC-FR-04, FMC-NFR-06: 15 s.
  final Duration locationTimeout;

  StreamSubscription<ParkingSpot?>? _subscription;
  bool _disposed = false;

  // ---------------------------------------------------------- live spot

  ParkingSpot? _spot;

  /// The spot as the server last confirmed it; `null` when there is none.
  ParkingSpot? get spot => _spot;

  bool _loaded = false;

  /// Whether the server has answered at least once.
  bool get isLoaded => _loaded;

  DataFailure? _loadFailure;

  /// Why the live spot cannot be shown now (FMC-FR-11: viewing needs a
  /// connection); `null` while it is up to date.
  DataFailure? get loadFailure => _loadFailure;

  /// Whether [spot] is the server's current data.
  bool get isLive => _loaded && _loadFailure == null;

  /// Starts following the spot.
  void start() {
    if (_disposed) return;
    unawaited(_subscription?.cancel());
    _subscription = _repository
        .watchSpot(ownerId)
        .listen(_onSpot, onError: _onLoadError);
  }

  /// Follows the spot again after [loadFailure].
  void retryLoad() {
    _loadFailure = null;
    _notify();
    start();
  }

  void _onSpot(ParkingSpot? spot) {
    if (_disposed) return;
    _spot = spot;
    _loaded = true;
    _loadFailure = null;
    final uncertain = _uncertain;
    if (uncertain != null && !_busy && uncertain.isShownBy(spot)) {
      // A late commit: the change reached the server after all.
      _uncertain = null;
      _failed = null;
      _failedInput = null;
      _confirmedLate = uncertain.change;
      _awaiting = uncertain;
    }
    if (!_applyAwaiting()) unawaited(_notifications?.sync(ownerId, spot));
    _notify();
  }

  /// When the server's data shows the change awaited, moves the reminder
  /// to this device if the user chose it here. Returns whether it did
  /// (that also syncs the reminder).
  bool _applyAwaiting() {
    final awaiting = _awaiting;
    final spot = _spot;
    if (awaiting == null || !isLive || !awaiting.isShownBy(spot)) {
      return false;
    }
    _awaiting = null;
    if (!awaiting.movesReminder || spot == null) return false;
    // A new spot's time saved is the server's, known only now.
    unawaited(_notifications?.selectedHere(ownerId, spot));
    return true;
  }

  void _onLoadError(Object error) {
    if (_disposed) return;
    // The reminder is left as it is: a network problem never cancels it.
    _loadFailure = error is DataException ? error.failure : DataFailure.unknown;
    _notify();
  }

  // ----------------------------------------------------------- location

  ParkingLocationPhase _phase = ParkingLocationPhase.idle;
  ParkingLocationPhase get phase => _phase;

  LocationFix? _fix;

  /// The location read for a new spot; kept in memory only.
  LocationFix? get fix => _fix;

  LocationAccess _access = LocationAccess.denied;

  /// Changes with every new reading, so an older, slower one never
  /// replaces a newer one.
  int _request = 0;

  /// Whether the location read is approximate (FMC-FR-03).
  bool get isApproximate {
    final accuracy = _fix?.accuracyMeters;
    return accuracy != null && accuracy > ParkingSpot.approximateAboveMeters;
  }

  /// Whether location is off for the whole device.
  bool get isLocationOff => _access == LocationAccess.servicesOff;

  /// Reads the location for "Parked here"; also the retry after
  /// [ParkingLocationPhase.timedOut].
  Future<void> locate() async {
    if (_phase == ParkingLocationPhase.checking ||
        _phase == ParkingLocationPhase.locating) {
      return;
    }
    final request = ++_request;
    _fix = null;
    _setPhase(ParkingLocationPhase.checking);
    final access = await _location.access();
    if (request != _request) return;
    await _continueWith(
      access,
      request,
      whenDenied: ParkingLocationPhase.explain,
    );
  }

  /// After the explanation: the system's own question.
  Future<void> allowLocation() async {
    final request = ++_request;
    _setPhase(ParkingLocationPhase.checking);
    final access = await _location.requestAccess();
    if (request != _request) return;
    await _continueWith(
      access,
      request,
      whenDenied: ParkingLocationPhase.blocked,
    );
  }

  Future<void> _continueWith(
    LocationAccess access,
    int request, {
    required ParkingLocationPhase whenDenied,
  }) async {
    _access = access;
    switch (access) {
      case LocationAccess.denied:
        return _setPhase(whenDenied);
      case LocationAccess.deniedForever:
        return _setPhase(ParkingLocationPhase.blocked);
      case LocationAccess.servicesOff:
        return _setPhase(ParkingLocationPhase.servicesOff);
      case LocationAccess.granted:
    }
    _setPhase(ParkingLocationPhase.locating);
    try {
      final fix = await _location.currentPrecise(timeout: locationTimeout);
      if (request != _request) return;
      _fix = fix;
      _setPhase(ParkingLocationPhase.located);
    } on Object catch (_) {
      // LocationUnavailableException, or anything else from the device.
      if (request == _request) _setPhase(ParkingLocationPhase.timedOut);
    }
  }

  Future<void> openLocationSettings() => _location.openSettings(_access);

  /// Back in the app: the user may have allowed the location or turned it
  /// on in the settings.
  Future<void> onResumed() async {
    if (_phase != ParkingLocationPhase.blocked &&
        _phase != ParkingLocationPhase.servicesOff) {
      return;
    }
    final request = _request;
    final access = await _location.access();
    if (request != _request || access != LocationAccess.granted) return;
    await locate();
  }

  /// Leaves the flow (e.g. the screen was closed); forgets the location.
  void resetLocation() {
    _request++;
    _fix = null;
    _setPhase(ParkingLocationPhase.idle);
  }

  // ------------------------------------------------------------ changes

  bool _busy = false;

  /// Completes when the running change has finished.
  Completer<void>? _running;

  /// Account deletion is running ([suspend]): no change starts.
  bool _suspended = false;

  /// Whether a change is running, or the account is being deleted; buttons
  /// are disabled meanwhile.
  bool get isBusy => _busy || _suspended;

  /// Account deletion (FMC-FR-15): no save, edit or removal starts from
  /// now on, so nothing recreates the spot or its reminder. Completes once
  /// a change already running has finished.
  Future<void> suspend() async {
    _suspended = true;
    _request++; // a location being read is not saved
    _notify();
    await _running?.future;
  }

  /// Account deletion failed: the account still exists. Changes are
  /// possible again and the reminder is kept in step with the spot.
  void resume() {
    if (!_suspended) return;
    _suspended = false;
    if (isLive) unawaited(_notifications?.sync(ownerId, _spot));
    _notify();
  }

  _Attempt? _uncertain;
  _Attempt? _awaiting;
  _Attempt? _failed;

  ParkingSpot? _failedInput;

  /// The input of the last change that failed, kept for the form and the
  /// retry; cleared once a change is saved.
  ParkingSpot? get failedInput => _failedInput;

  /// Whether the last failed change may still reach the server.
  bool get hasUncertainChange => _uncertain != null;

  ParkingChange? _confirmedLate;

  /// A change reported as failed that the server applied after all; shown
  /// once, then [acknowledgeLate].
  ParkingChange? get confirmedLate => _confirmedLate;

  void acknowledgeLate() {
    _confirmedLate = null;
    _notify();
  }

  /// Before saving a newly chosen reminder: asks for the notification
  /// permission when it was not asked yet (PRD §9.3). The end time is saved
  /// whatever the answer (FMC-FR-07).
  Future<void> prepareReminder() async =>
      _notifications?.requestPermissionIfNeeded();

  /// Saves the location read ([fix]) as the new spot, replacing the current
  /// one ("Parked somewhere new", FMC-FR-13, after the user confirmed).
  Future<ParkingResult> saveHere({
    String? note,
    DateTime? endTime,
    int? reminderMinutes,
  }) {
    final fix = _fix;
    if (fix == null) {
      throw StateError('saveHere needs a location: call locate() first');
    }
    return _saveNew(
      _newSpot(
        fix: fix,
        note: note,
        endTime: endTime,
        reminderMinutes: reminderMinutes,
      ),
    );
  }

  /// Saves a spot with a note and no location (FMC-FR-04).
  Future<ParkingResult> saveNoteOnly({
    required String note,
    DateTime? endTime,
    int? reminderMinutes,
  }) => _saveNew(
    _newSpot(note: note, endTime: endTime, reminderMinutes: reminderMinutes),
  );

  ParkingSpot _newSpot({
    LocationFix? fix,
    String? note,
    DateTime? endTime,
    int? reminderMinutes,
  }) => ParkingSpot(
    savedAt: _clock(),
    location: fix?.point,
    accuracyMeters: fix?.accuracyMeters,
    note: ParkingValidators.normalizeNote(note),
    endTime: endTime,
    reminderMinutes: endTime == null ? null : reminderMinutes,
  );

  Future<ParkingResult> _saveNew(ParkingSpot spot) {
    if (isBusy) return Future.value(ParkingResult.busy);
    final errors = ParkingValidators.save(spot, now: _clock());
    if (errors.isNotEmpty) return Future.value(ParkingResult.invalid(errors));
    return _run(
      _Attempt(
        ParkingChange.save,
        spot,
        previousSavedAt: _spot?.savedAt,
        movesReminder: true,
      ),
      () => _repository.saveNewSpot(ownerId, spot),
      reminderChanged: spot.reminderMinutes != null,
    );
  }

  /// Changes the note, end time and reminder of the current spot
  /// (FMC-FR-05 to FR-07). Each value replaces the current one; `null`
  /// removes it.
  Future<ParkingResult> edit({
    String? note,
    DateTime? endTime,
    int? reminderMinutes,
  }) {
    if (isBusy) return Future.value(ParkingResult.busy);
    final current = _spot;
    if (current == null) {
      return Future.value(const ParkingResult.failed(DataFailure.notFound));
    }
    final next = ParkingSpot(
      savedAt: current.savedAt,
      location: current.location,
      accuracyMeters: current.accuracyMeters,
      note: ParkingValidators.normalizeNote(note),
      endTime: endTime,
      reminderMinutes: endTime == null ? null : reminderMinutes,
    );
    return _edit(current, next);
  }

  Future<ParkingResult> _edit(ParkingSpot current, ParkingSpot next) {
    final errors = ParkingValidators.save(
      next,
      previous: current,
      now: _clock(),
    );
    if (errors.isNotEmpty) return Future.value(ParkingResult.invalid(errors));
    if (next == current && _uncertain == null) {
      return Future.value(const ParkingResult.saved());
    }
    final scheduleChanged =
        next.endTime != current.endTime ||
        next.reminderMinutes != current.reminderMinutes;
    return _run(
      _Attempt(ParkingChange.edit, next, movesReminder: scheduleChanged),
      () => _repository.updateSpot(ownerId, next),
      reminderChanged: scheduleChanged && next.reminderMinutes != null,
    );
  }

  /// "Found" (FMC-FR-12): removes the spot and its reminder. A newer spot
  /// saved on another device meanwhile is kept (fails with notFound).
  Future<ParkingResult> found() {
    if (isBusy) return Future.value(ParkingResult.busy);
    final current = _spot;
    if (current == null) {
      // Nothing to remove, as far as the server's data shows.
      return Future.value(
        isLive
            ? const ParkingResult.saved()
            : ParkingResult.failed(_loadFailure ?? DataFailure.network),
      );
    }
    return _found(current);
  }

  Future<ParkingResult> _found(ParkingSpot current) => _run(
    _Attempt(ParkingChange.found, current),
    () => _repository.deleteSpot(ownerId, savedAt: current.savedAt),
    onSaved: () => _notifications?.sync(ownerId, null),
  );

  /// Runs the last failed change again with the same input. When the
  /// server's data already shows it (a late commit), nothing is sent.
  Future<ParkingResult> retry() {
    if (isBusy) return Future.value(ParkingResult.busy);
    final failed = _failed;
    if (failed == null) return Future.value(const ParkingResult.saved());
    return switch (failed.change) {
      ParkingChange.save => _saveNew(
        ParkingSpot(
          savedAt: _clock(),
          location: failed.spot.location,
          accuracyMeters: failed.spot.accuracyMeters,
          note: failed.spot.note,
          endTime: failed.spot.endTime,
          reminderMinutes: failed.spot.reminderMinutes,
        ),
      ),
      ParkingChange.edit =>
        _spot == null || _spot!.savedAt != failed.spot.savedAt
            ? Future.value(const ParkingResult.failed(DataFailure.notFound))
            : _edit(_spot!, failed.spot),
      ParkingChange.found => _found(failed.spot),
    };
  }

  Future<ParkingResult> _run(
    _Attempt attempt,
    Future<void> Function() write, {
    bool reminderChanged = false,
    Future<void>? Function()? onSaved,
  }) async {
    if (_busy || _suspended) return ParkingResult.busy;
    final uncertain = _uncertain;
    if (uncertain != null &&
        isLive &&
        uncertain.isSameAs(attempt) &&
        uncertain.isShownBy(_spot)) {
      // Applied after all: confirmed by the server's data, not sent again.
      _uncertain = null;
      _failed = null;
      _failedInput = null;
      _awaiting = uncertain;
      _applyAwaiting();
      return ParkingResult.saved(await _delivery(reminderChanged));
    }
    _busy = true;
    final running = _running = Completer<void>();
    _notify();
    try {
      await write();
      if (_disposed) return const ParkingResult.saved();
      _uncertain = null;
      _failed = null;
      _failedInput = null;
      if (attempt.change == ParkingChange.edit && attempt.movesReminder) {
        // The spot's time saved is known: the reminder moves now.
        await _notifications?.selectedHere(ownerId, attempt.spot);
      } else {
        _awaiting = attempt;
        // The server's data may already show it.
        _applyAwaiting();
      }
      await onSaved?.call();
      return ParkingResult.saved(await _delivery(reminderChanged));
    } on DataException catch (e) {
      _failed = attempt;
      _failedInput = attempt.spot;
      _uncertain = _mayHaveApplied(e.failure) ? attempt : null;
      return ParkingResult.failed(e.failure);
    } finally {
      _busy = false;
      running.complete();
      _notify();
    }
  }

  /// Without the server's answer the change may have been applied.
  static bool _mayHaveApplied(DataFailure failure) =>
      failure == DataFailure.network || failure == DataFailure.unknown;

  Future<ParkingReminderDelivery> _delivery(bool reminderChanged) async {
    if (!reminderChanged) return ParkingReminderDelivery.none;
    final notifications = _notifications;
    if (notifications == null) return ParkingReminderDelivery.unavailable;
    return await notifications.permission() == NotificationPermission.granted
        ? ParkingReminderDelivery.scheduled
        : ParkingReminderDelivery.notAllowed;
  }

  void _setPhase(ParkingLocationPhase phase) {
    if (_disposed) return;
    _phase = phase;
    notifyListeners();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

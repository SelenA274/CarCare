import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/formatting/stored_length_formatter.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../application/parking_controller.dart';
import '../domain/parking_spot.dart';
import '../domain/parking_validators.dart';
import 'parking_texts.dart';
import 'parking_widgets.dart';

/// What the user is changing on the parking spot: the note, the end time
/// and the reminder (FMC-FR-05 to FR-07).
///
/// Owned by FMC-SCR-01, not by the sheet, so closing the sheet by mistake
/// never loses what was typed (FMC-FR-11).
class ParkingEditDraft extends ChangeNotifier {
  final TextEditingController note = TextEditingController();

  DateTime? _endTime;
  DateTime? get endTime => _endTime;

  int? _reminder;
  int? get reminder => _reminder;

  /// The spot the draft was filled from; refilled when it changes and the
  /// user has not changed anything (their input is never replaced).
  ParkingSpot? _of;

  ParkingFieldError? _noteError;
  ParkingFieldError? get noteError => _noteError;

  ParkingFieldError? _scheduleError;
  ParkingFieldError? get scheduleError => _scheduleError;

  DataFailure? _failure;

  /// Why the last save failed.
  DataFailure? get failure => _failure;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  bool get isDirty {
    final spot = _of;
    if (spot == null) return false;
    return ParkingValidators.normalizeNote(note.text) != spot.note ||
        _endTime != spot.endTime ||
        _reminder != spot.reminderMinutes;
  }

  /// Follows the server's [spot]: refilled unless the user changed it;
  /// input for a spot that was replaced (another time saved) no longer
  /// applies to anything.
  void sync(ParkingSpot? spot) {
    if (spot == _of || (isDirty && spot?.savedAt == _of?.savedAt)) return;
    _of = spot;
    note.text = spot?.note ?? '';
    _endTime = spot?.endTime;
    _reminder = spot?.reminderMinutes;
    _noteError = null;
    _scheduleError = null;
    notifyListeners();
  }

  /// The next [sync] fills the draft again, whatever was changed.
  void discard() => _of = null;

  void noteChanged() {
    _noteError = null;
    _failure = null;
    notifyListeners();
  }

  void setEnd(DateTime end, {required DateTime now}) {
    // 15 minutes is preselected while still ahead (FMC-FR-06, D4).
    if (_endTime == null && _reminder == null) {
      _reminder = ParkingReminder.defaultFor(end, now: now);
    }
    _endTime = end;
    _scheduleError = null;
    _failure = null;
    notifyListeners();
  }

  void removeEnd() {
    _endTime = null;
    _reminder = null;
    _scheduleError = null;
    _failure = null;
    notifyListeners();
  }

  void setReminder(int? minutes) {
    _reminder = minutes;
    _scheduleError = null;
    notifyListeners();
  }

  void saveStarted() {
    _failure = null;
    _isSaving = true;
    notifyListeners();
  }

  void saveEnded() {
    _isSaving = false;
    notifyListeners();
  }

  /// [spot] now has these details; the server's data follows.
  void saved(ParkingSpot spot) {
    _of = ParkingSpot(
      savedAt: spot.savedAt,
      location: spot.location,
      accuracyMeters: spot.accuracyMeters,
      note: ParkingValidators.normalizeNote(note.text),
      endTime: _endTime,
      reminderMinutes: _endTime == null ? null : _reminder,
    );
    notifyListeners();
  }

  void rejected(List<ParkingFieldError> errors) {
    _noteError = errors
        .where(
          (e) =>
              e == ParkingFieldError.noteRequired ||
              e == ParkingFieldError.noteTooLong,
        )
        .firstOrNull;
    _scheduleError = errors
        .where(
          (e) =>
              e == ParkingFieldError.endTimeInPast ||
              e == ParkingFieldError.reminderPassed,
        )
        .firstOrNull;
    notifyListeners();
  }

  /// Nothing changed; the input is kept (FMC-FR-11).
  void failed(DataFailure? failure) {
    _failure = failure;
    notifyListeners();
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }
}

/// Opens the note, end time and reminder of the current spot. [onSave]
/// saves [draft] and returns whether the server confirmed it; the sheet
/// then closes.
Future<void> showParkingEditSheet(
  BuildContext context, {
  required ParkingController parking,
  required ParkingEditDraft draft,
  required Future<bool> Function() onSave,
  required DateTime Function() clock,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => ParkingEditSheet(
    parking: parking,
    draft: draft,
    onSave: onSave,
    clock: clock,
  ),
);

class ParkingEditSheet extends StatefulWidget {
  const ParkingEditSheet({
    super.key,
    required this.parking,
    required this.draft,
    required this.onSave,
    required this.clock,
  });

  final ParkingController parking;
  final ParkingEditDraft draft;
  final Future<bool> Function() onSave;
  final DateTime Function() clock;

  @override
  State<ParkingEditSheet> createState() => _ParkingEditSheetState();
}

class _ParkingEditSheetState extends State<ParkingEditSheet> {
  ParkingEditDraft get _draft => widget.draft;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Reminders whose time passes meanwhile are no longer offered.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = widget.clock();
    final current = _draft.endTime ?? _defaultEnd(now);
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today,
      // The PRD sets no limit; the picker needs one.
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    _draft.setEnd(
      DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      ),
      now: widget.clock(),
    );
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final current = _draft.endTime ?? _defaultEnd(widget.clock());
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null || !mounted) return;
    _draft.setEnd(
      DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      ),
      now: widget.clock(),
    );
  }

  /// An hour from now, to the next 5 minutes.
  static DateTime _defaultEnd(DateTime now) {
    final later = now.add(const Duration(hours: 1));
    final minute = (later.minute / 5).ceil() * 5;
    return DateTime(later.year, later.month, later.day, later.hour, minute);
  }

  Future<void> _save() async {
    final saved = await widget.onSave();
    if (!saved || !mounted) return;
    // Not when the user closed the sheet meanwhile: that would close the
    // screen below it.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.page,
        ),
        child: ContentWidth(
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.parking, _draft]),
            builder: (context, _) =>
                widget.parking.isLoaded && widget.parking.spot == null
                // Found on another device meanwhile.
                ? MessageBanner.info(
                    message: l10n.parkingGone,
                    icon: Icons.info_outline,
                  )
                : _form(l10n),
          ),
        ),
      ),
    );
  }

  Widget _form(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final now = widget.clock();
    final end = _draft.endTime;
    final reminder = _draft.reminder;
    final available = end == null
        ? const <int>[]
        : ParkingReminder.available(end, now: now);
    final busy = widget.parking.isBusy || _draft.isSaving;
    return Column(
      key: const Key('parking.form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            l10n.parkingDetailsSection,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        OwnSemantics(
          child: TextField(
            key: const Key('parking.editNote'),
            controller: _draft.note,
            enabled: !busy,
            // Input past 100 units is not accepted (FMC-AC-08), counted as
            // the server counts it, without splitting a character.
            inputFormatters: const [
              StoredLengthLimitFormatter(ParkingValidators.maxNoteLength),
            ],
            buildCounter: storedLengthCounter(
              _draft.note,
              ParkingValidators.maxNoteLength,
            ),
            onChanged: (_) => _draft.noteChanged(),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.parkingNoteLabel,
              hintText: l10n.parkingNoteHint,
              errorText: l10n.parkingNoteError(_draft.noteError),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        // The label and the value are read together.
        OwnSemantics(
          child: Column(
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
        if (l10n.parkingScheduleError(_draft.scheduleError)
            case final error?) ...[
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
                onPressed: busy ? null : _draft.removeEnd,
              ),
            ],
          ),
        if (end != null) ...[
          const SizedBox(height: AppSpacing.lg),
          OwnSemantics(
            child: Text(
              l10n.parkingReminderLabel,
              style: theme.textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                key: const Key('parking.reminder.none'),
                label: Text(l10n.parkingReminderNone),
                selected: reminder == null,
                onSelected: busy ? null : (_) => _draft.setReminder(null),
              ),
              for (final minutes in ParkingReminder.options)
                ChoiceChip(
                  key: Key('parking.reminder.$minutes'),
                  label: Text(l10n.parkingReminderOption(minutes)),
                  selected: reminder == minutes,
                  // A reminder already due can't be chosen (FMC-FR-06).
                  onSelected: busy || !available.contains(minutes)
                      ? null
                      : (_) => _draft.setReminder(minutes),
                ),
            ],
          ),
          if (available.length < ParkingReminder.options.length) ...[
            const SizedBox(height: AppSpacing.xs),
            OwnSemantics(
              child: Text(
                l10n.parkingReminderPassedHint,
                key: const Key('parking.reminderPassedHint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
        if (_draft.failure case final failure?) ...[
          const SizedBox(height: AppSpacing.lg),
          OwnSemantics(
            child: MessageBanner.error(
              key: const Key('parking.editError'),
              message: l10n.parkingChangesFailed(
                l10n.dataFailureMessage(failure),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AppPrimaryButton(
          key: const Key('parking.saveChanges'),
          icon: Icons.save_outlined,
          label: l10n.parkingSaveChanges,
          isLoading: _draft.isSaving && widget.parking.isBusy,
          loadingSemanticsLabel: l10n.parkingSaving,
          onPressed: busy || !_draft.isDirty ? null : _save,
        ),
      ],
    );
  }
}

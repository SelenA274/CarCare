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
import '../domain/parking_validators.dart';
import 'parking_texts.dart';

/// Shows the sheet for "Parked here" when the location cannot be read at
/// once (FMC-FR-04): the explanation before the system's question, a
/// declined or turned-off location (settings), or no location within 15 s
/// (retry). A note-only parking can always be saved from it.
///
/// Returns whether a spot was saved (confirmed by the server).
Future<bool> showParkingLocationSheet(
  BuildContext context, {
  required ParkingController parking,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => ParkingLocationSheet(parking: parking),
    ) ??
    false;

class ParkingLocationSheet extends StatefulWidget {
  const ParkingLocationSheet({super.key, required this.parking});

  final ParkingController parking;

  @override
  State<ParkingLocationSheet> createState() => _ParkingLocationSheetState();
}

class _ParkingLocationSheetState extends State<ParkingLocationSheet>
    with WidgetsBindingObserver {
  ParkingController get _parking => widget.parking;

  /// The note typed earlier is kept after a failed save (FMC-AC-18).
  late final TextEditingController _note = TextEditingController(
    text: switch (_parking.failedInput) {
      final failed? when !failed.hasLocation => failed.note,
      _ => null,
    },
  );

  ParkingFieldError? _noteError;
  DataFailure? _failure;

  /// Which save runs, for its progress indicator.
  bool _savingNote = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _note.dispose();
    super.dispose();
  }

  /// Back from the settings: the location may be allowed or on now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _parking.onResumed();
  }

  Future<void> _allow() async {
    await _parking.allowLocation();
    if (_parking.phase == ParkingLocationPhase.located) await _saveHere();
  }

  Future<void> _retryLocation() async {
    await _parking.locate();
    if (_parking.phase == ParkingLocationPhase.located) await _saveHere();
  }

  Future<void> _saveHere() async {
    setState(() {
      _failure = null;
      _savingNote = false;
    });
    _handle(await _parking.saveHere());
  }

  Future<void> _saveNote() async {
    final error = ParkingValidators.note(_note.text, hasLocation: false);
    setState(() {
      _noteError = error;
      _failure = null;
      _savingNote = true;
    });
    if (error != null) return;
    _handle(await _parking.saveNoteOnly(note: _note.text));
  }

  void _handle(ParkingResult result) {
    if (!mounted) return;
    switch (result.outcome) {
      case ParkingOutcome.saved:
        Navigator.of(context).pop(true);
      case ParkingOutcome.invalid:
        setState(() => _noteError = result.errors.firstOrNull);
      case ParkingOutcome.failed:
        // Nothing saved; the note stays in the field (FMC-FR-11).
        setState(() => _failure = result.failure);
      case ParkingOutcome.busy:
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _parking,
      builder: (context, _) {
        final busy = _parking.isBusy;
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              0,
              AppSpacing.page,
              AppSpacing.page,
            ),
            child: ContentWidth(
              child: Column(
                key: const Key('parking.sheet'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.parkingSheetTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ..._location(l10n, theme, busy),
                  if (_failure case final failure?) ...[
                    const SizedBox(height: AppSpacing.lg),
                    MessageBanner.error(
                      key: const Key('parking.saveError'),
                      message: l10n.parkingSaveFailed(
                        l10n.dataFailureMessage(failure),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  const Divider(),
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.parkingNoteOnlyTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('parking.note'),
                    controller: _note,
                    enabled: !busy,
                    // Counted as the server counts it (emoji count 2 or
                    // more); input past 100 is not accepted (FMC-AC-08).
                    inputFormatters: const [
                      StoredLengthLimitFormatter(
                        ParkingValidators.maxNoteLength,
                      ),
                    ],
                    buildCounter: storedLengthCounter(
                      _note,
                      ParkingValidators.maxNoteLength,
                    ),
                    onChanged: (_) {
                      if (_noteError != null) {
                        setState(() => _noteError = null);
                      }
                    },
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.parkingNoteLabel,
                      hintText: l10n.parkingNoteHint,
                      errorText: l10n.parkingNoteError(_noteError),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppPrimaryButton(
                    key: const Key('parking.saveNoteOnly'),
                    icon: Icons.edit_note,
                    label: l10n.parkingSaveNoteOnly,
                    isLoading: busy && _savingNote,
                    loadingSemanticsLabel: l10n.parkingSaving,
                    onPressed: busy ? null : _saveNote,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _location(AppLocalizations l10n, ThemeData theme, bool busy) {
    Widget message(Key key, String text) => MessageBanner.info(
      key: key,
      message: text,
      icon: Icons.location_off_outlined,
    );
    Widget settings() => AppSecondaryButton(
      key: const Key('parking.openSettings'),
      icon: Icons.settings_outlined,
      label: l10n.parkingOpenSettings,
      onPressed: busy ? null : _parking.openLocationSettings,
    );
    return switch (_parking.phase) {
      ParkingLocationPhase.idle ||
      ParkingLocationPhase.checking ||
      ParkingLocationPhase.locating => [
        Row(
          key: const Key('parking.locating'),
          children: [
            const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(l10n.parkingLocating)),
          ],
        ),
      ],
      ParkingLocationPhase.explain => [
        Text(
          l10n.parkingLocationWhy,
          key: const Key('parking.locationWhy'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          key: const Key('parking.allowLocation'),
          icon: Icons.my_location,
          label: l10n.parkingLocationAllow,
          onPressed: busy ? null : _allow,
        ),
      ],
      ParkingLocationPhase.blocked => [
        message(
          const Key('parking.locationDenied'),
          l10n.parkingLocationDenied,
        ),
        const SizedBox(height: AppSpacing.lg),
        settings(),
      ],
      ParkingLocationPhase.servicesOff => [
        message(const Key('parking.locationOff'), l10n.parkingLocationOff),
        const SizedBox(height: AppSpacing.lg),
        settings(),
      ],
      ParkingLocationPhase.timedOut => [
        message(
          const Key('parking.locationTimeout'),
          l10n.parkingLocationTimeout,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          key: const Key('parking.retryLocation'),
          icon: Icons.refresh,
          label: l10n.commonRetry,
          onPressed: busy ? null : _retryLocation,
        ),
      ],
      ParkingLocationPhase.located => [
        Text(l10n.parkingLocationFound, style: theme.textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          key: const Key('parking.saveLocation'),
          icon: Icons.local_parking,
          label: l10n.parkingSaveLocation,
          isLoading: busy && !_savingNote,
          loadingSemanticsLabel: l10n.parkingSaving,
          onPressed: busy ? null : _saveHere,
        ),
      ],
    };
  }
}

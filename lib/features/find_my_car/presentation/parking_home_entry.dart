import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../application/parking_controller.dart';
import '../domain/parking_spot.dart';
import 'parking_location_sheet.dart';
import 'parking_texts.dart';

/// Opens FMC-SCR-01; [justSaved] after a new spot was saved (the screen
/// then confirms it, FMC §8.3).
typedef OpenParkingDetails = void Function({required bool justSaved});

/// Find My Car on Home (SCR-02): the "Parked here" button next to the
/// refuel / charge actions, or the "Car parked" card (FMC-FR-01, FR-02,
/// FR-04, FR-08, FR-11).
///
/// * With an active vehicle and no spot: the button (FMC-FR-01).
/// * With a spot confirmed by the server: the card, also without an active
///   vehicle (FMC §6.4), until "Found".
/// * Without the server's data (offline): a message and retry; nothing
///   cached is shown (FMC-FR-11).
/// * Nothing otherwise.
class ParkingHomeEntry extends StatefulWidget {
  const ParkingHomeEntry({
    super.key,
    required this.parking,
    required this.hasActiveVehicle,
    this.onOpenDetails,
    this.padding = EdgeInsets.zero,
    this.clock,
  });

  final ParkingController parking;
  final bool hasActiveVehicle;

  /// Opens FMC-SCR-01 (next step); without it the card is not tappable.
  final OpenParkingDetails? onOpenDetails;

  /// Around the entry when something is shown.
  final EdgeInsetsGeometry padding;

  /// The time for the time left (tests); the device's otherwise.
  final DateTime Function()? clock;

  @override
  State<ParkingHomeEntry> createState() => _ParkingHomeEntryState();
}

class _ParkingHomeEntryState extends State<ParkingHomeEntry> {
  ParkingController get _parking => widget.parking;

  /// The last save started here that failed (FMC-FR-11).
  DataFailure? _saveFailure;

  /// Whether a save was started from this button (its progress).
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _parking.addListener(_onParking);
  }

  @override
  void didUpdateWidget(ParkingHomeEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parking != widget.parking) {
      oldWidget.parking.removeListener(_onParking);
      widget.parking.addListener(_onParking);
    }
  }

  @override
  void dispose() {
    _parking.removeListener(_onParking);
    super.dispose();
  }

  /// A change reported as failed that reached the server after all.
  void _onParking() {
    if (_parking.confirmedLate == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    _parking.acknowledgeLate();
    setState(() => _saveFailure = null);
    if (messenger != null) {
      showResultSnackBar(
        messenger,
        key: const Key('parking.savedLate'),
        message: l10n.parkingSavedLate,
      );
    }
  }

  Future<void> _parkHere() async {
    // Checked at once: two taps can arrive before the button is rebuilt
    // as disabled or replaced by the card (FMC-AC-04).
    if (_starting || _parking.isBusy || _parking.spot != null) return;
    setState(() {
      _starting = true;
      _saveFailure = null;
    });
    try {
      await _parking.locate();
      if (!mounted) return;
      if (_parking.phase == ParkingLocationPhase.located) {
        _onResult(await _parking.saveHere());
        return;
      }
    } finally {
      // The sheet shows its own progress from here.
      if (mounted) setState(() => _starting = false);
    }
    if (!mounted) return;
    final saved = await showParkingLocationSheet(context, parking: _parking);
    if (saved) _onSaved();
  }

  Future<void> _retry() async {
    if (_starting || _parking.isBusy) return;
    setState(() {
      _starting = true;
      _saveFailure = null;
    });
    try {
      _onResult(await _parking.retry());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _onResult(ParkingResult result) {
    if (!mounted) return;
    switch (result.outcome) {
      case ParkingOutcome.saved:
        _onSaved();
      case ParkingOutcome.failed:
        setState(() => _saveFailure = result.failure);
      case ParkingOutcome.invalid:
      case ParkingOutcome.busy:
    }
  }

  void _onSaved() {
    if (!mounted) return;
    _parking.resetLocation();
    setState(() => _saveFailure = null);
    final openDetails = widget.onOpenDetails;
    if (openDetails != null) {
      // FMC-SCR-01 confirms the new spot itself (FMC §8.3).
      openDetails(justSaved: true);
      return;
    }
    showResultSnackBar(
      ScaffoldMessenger.of(context),
      key: const Key('parking.saved'),
      message: AppLocalizations.of(context).parkingSaved,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _parking,
    builder: (context, _) {
      final child = _content(context);
      return child == null
          ? const SizedBox.shrink(key: Key('parking.none'))
          : Padding(padding: widget.padding, child: child);
    },
  );

  Widget? _content(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spot = _parking.spot;
    final showable = widget.hasActiveVehicle || spot != null;
    if (_parking.loadFailure case final failure?) {
      if (!showable) return null;
      // Viewing needs a connection: nothing cached is shown (FMC-FR-11).
      return Column(
        key: const Key('parking.loadError'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its own accessibility node, never merged into Home's next
          // section heading (found with TalkBack on Android).
          Semantics(
            container: true,
            child: MessageBanner.error(
              message: l10n.parkingLoadFailed(l10n.dataFailureMessage(failure)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('parking.retryLoad'),
            icon: Icons.refresh,
            label: l10n.commonRetry,
            onPressed: _parking.retryLoad,
          ),
        ],
      );
    }
    if (spot != null) {
      return _ParkedCard(
        spot: spot,
        clock: widget.clock ?? DateTime.now,
        onTap: widget.onOpenDetails == null
            ? null
            : () => widget.onOpenDetails!(justSaved: false),
      );
    }
    if (!widget.hasActiveVehicle) return null;
    final loading = !_parking.isLoaded;
    final working = _starting || _parking.isBusy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPrimaryButton(
          key: const Key('parking.parkedHere'),
          icon: Icons.local_parking,
          label: l10n.parkingParkedHere,
          isLoading: loading || working,
          loadingSemanticsLabel: loading
              ? l10n.parkingLoading
              : _parking.isBusy
              ? l10n.parkingSaving
              : l10n.parkingLocating,
          onPressed: _parkHere,
        ),
        if (_saveFailure case final failure?) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            container: true,
            child: MessageBanner.error(
              key: const Key('parking.homeSaveError'),
              message: l10n.parkingSaveFailed(l10n.dataFailureMessage(failure)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('parking.retrySave'),
            icon: Icons.refresh,
            label: l10n.commonRetry,
            onPressed: working ? null : _retry,
          ),
        ],
      ],
    );
  }
}

/// "Car parked" (FMC-FR-08): the note and the time left, or "Parking time
/// has ended", as text and icon, never colour alone (FMC §8.5).
class _ParkedCard extends StatefulWidget {
  const _ParkedCard({required this.spot, required this.clock, this.onTap});

  final ParkingSpot spot;
  final DateTime Function() clock;
  final VoidCallback? onTap;

  @override
  State<_ParkedCard> createState() => _ParkedCardState();
}

class _ParkedCardState extends State<_ParkedCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_ParkedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spot.endTime != widget.spot.endTime) _schedule();
  }

  /// Updates the time left each minute while the parking runs.
  void _schedule() {
    _tick?.cancel();
    _tick = null;
    final spot = widget.spot;
    if (spot.endTime == null || spot.hasEnded(widget.clock())) return;
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.spot.hasEnded(widget.clock())) _tick?.cancel();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spot = widget.spot;
    final now = widget.clock();
    final end = spot.endTime;
    final ended = spot.hasEnded(now);
    final note = spot.note;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    Widget line(IconData icon, String text, TextStyle? style, Key key) => Row(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icon, size: 20, color: style?.color)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: style)),
      ],
    );

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            child: const Icon(Icons.local_parking),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.parkingCardTitle, style: theme.textTheme.titleMedium),
              if (note != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  note,
                  key: const Key('parking.cardNote'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (end != null) ...[
                const SizedBox(height: AppSpacing.sm),
                if (ended)
                  line(
                    Icons.timer_off_outlined,
                    l10n.parkingTimeEnded,
                    theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                    const Key('parking.cardEnded'),
                  )
                else
                  line(
                    Icons.timer_outlined,
                    '${l10n.parkingTimeLeft(l10n.parkingDuration(end.difference(now)))}'
                    ' · ${l10n.parkingEndTime(end, now)}',
                    muted,
                    const Key('parking.cardTimeLeft'),
                  ),
              ],
            ],
          ),
        ),
        if (widget.onTap != null)
          ExcludeSemantics(
            child: Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left
                  : Icons.chevron_right,
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );

    // Read as one item: title, note and time (and a button when it opens
    // FMC-SCR-01).
    return MergeSemantics(
      key: const Key('parking.card'),
      child: Semantics(
        button: widget.onTap != null,
        hint: widget.onTap == null ? null : l10n.parkingCardOpen,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

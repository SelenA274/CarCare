import 'package:flutter/material.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../application/parking_controller.dart';
import '../domain/parking_spot.dart';
import 'parking_details_screen.dart';
import 'parking_location_sheet.dart';
import 'parking_texts.dart';
import 'parking_widgets.dart';

/// Opens FMC-SCR-01; [justSaved] after a new spot was saved (the screen
/// then confirms it, FMC §8.3).
typedef OpenParkingDetails = void Function({required bool justSaved});

/// Find My Car on Home (SCR-02): the "Parked here" button next to the
/// refuel / charge actions, or the "Car parked" card (FMC-FR-01, FR-02,
/// FR-04, FR-08, FR-11).
///
/// * With an active vehicle and no spot: the button (FMC-FR-01).
/// * With a spot confirmed by the server: the card, also without an active
///   vehicle (FMC §6.4), until "Found". Walking directions (with a
///   location) and "Found" work from the card as on FMC-SCR-01.
/// * Without the server's data (offline): a message and retry; nothing
///   cached is shown (FMC-FR-11).
/// * Nothing otherwise.
class ParkingHomeEntry extends StatefulWidget {
  const ParkingHomeEntry({
    super.key,
    required this.parking,
    required this.hasActiveVehicle,
    required this.links,
    this.onOpenDetails,
    this.padding = EdgeInsets.zero,
    this.clock,
  });

  final ParkingController parking;
  final bool hasActiveVehicle;

  /// Opens walking directions (FMC-FR-10).
  final LinkOpener links;

  /// Opens FMC-SCR-01; without it the card is not tappable.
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

  /// Directions are being opened from the card.
  bool _navigating = false;

  /// The question before "Found" is open.
  bool _confirming = false;

  /// Why an action of the card did not complete, and the spot (its time
  /// saved) it was for: never shown on a newer one.
  String? _cardError;
  DateTime? _cardErrorOf;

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
    setState(() {
      _saveFailure = null;
      _cardError = null;
    });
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

  bool get _cardBusy => _parking.isBusy || _navigating;

  void _setCardError(ParkingSpot spot, String? message) => setState(() {
    _cardError = message;
    _cardErrorOf = spot.savedAt;
  });

  Future<void> _navigate(ParkingSpot spot) async {
    final car = spot.location;
    if (car == null || _cardBusy) return;
    final l10n = AppLocalizations.of(context);
    _setCardError(spot, null);
    setState(() => _navigating = true);
    try {
      final result = await widget.links.openWeb(
        ParkingDetailsScreen.walkingRoute(car),
      );
      if (mounted) _setCardError(spot, l10n.parkingNavigateError(result));
    } finally {
      if (mounted) setState(() => _navigating = false);
    }
  }

  /// Removes the spot and its reminder, once confirmed (FMC-FR-12). The card stays until
  /// the server's data no longer has the spot.
  Future<void> _found(ParkingSpot spot) async {
    if (_cardBusy || _confirming) return;
    final l10n = AppLocalizations.of(context);
    _confirming = true;
    final confirmed = await confirmParkingFound(context);
    _confirming = false;
    // Not a spot saved on another device while the question was open.
    if (!confirmed || !mounted || _parking.spot?.savedAt != spot.savedAt) {
      return;
    }
    _setCardError(spot, null);
    final result = await _parking.found();
    if (!mounted) return;
    if (result.failure case final failure?) {
      _setCardError(
        spot,
        l10n.parkingFoundFailed(l10n.dataFailureMessage(failure)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _parking,
    builder: (context, _) {
      final child = _content(context);
      return child == null
          ? const SizedBox.shrink(key: Key('parking.none'))
          : Padding(
              padding: widget.padding,
              child: ContentFade(
                phase: (_parking.loadFailure != null, _parking.spot == null),
                child: child,
              ),
            );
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
        onNavigate: spot.hasLocation ? () => _navigate(spot) : null,
        onFound: () => _found(spot),
        isBusy: _cardBusy,
        error: _cardErrorOf == spot.savedAt ? _cardError : null,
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
/// has ended", as text and icon, never colour alone (FMC §8.5); below them
/// walking directions and "Found". Tapping the rest opens FMC-SCR-01.
class _ParkedCard extends StatelessWidget {
  const _ParkedCard({
    required this.spot,
    required this.clock,
    required this.onFound,
    required this.isBusy,
    this.onTap,
    this.onNavigate,
    this.error,
  });

  final ParkingSpot spot;
  final DateTime Function() clock;
  final VoidCallback? onTap;

  /// `null` for a note-only spot: there is nowhere to navigate to.
  final VoidCallback? onNavigate;
  final VoidCallback onFound;
  final bool isBusy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final found = AppSecondaryButton(
      key: const Key('parking.cardFound'),
      icon: Icons.check_circle_outline,
      label: l10n.parkingFound,
      onPressed: isBusy ? null : onFound,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Read as one item: title, note and time (and a button when it
          // opens FMC-SCR-01).
          MergeSemantics(
            key: const Key('parking.card'),
            child: Semantics(
              button: onTap != null,
              hint: onTap == null ? null : l10n.parkingCardOpen,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: ParkingTicker(
                    spot: spot,
                    clock: clock,
                    builder: _details,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error case final message?) ...[
                  OwnSemantics(
                    child: MessageBanner.error(
                      key: const Key('parking.cardError'),
                      message: message,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (onNavigate case final navigate?)
                  ParkingActionPair(
                    first: AppPrimaryButton(
                      key: const Key('parking.cardNavigate'),
                      icon: Icons.directions_walk,
                      label: l10n.parkingNavigate,
                      onPressed: isBusy ? null : navigate,
                    ),
                    second: found,
                  )
                else
                  found,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final note = spot.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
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
                  Text(
                    l10n.parkingCardTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (note != null)
                    Text(
                      note,
                      key: const Key('parking.cardNote'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  if (spot.endTime == null)
                    Text(
                      l10n.parkingSavedAt(
                        l10n.parkingDateTime(spot.savedAt, now),
                      ),
                      key: const Key('parking.cardSavedAt'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              ExcludeSemantics(
                child: Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left
                      : Icons.chevron_right,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (spot.endTime != null) ...[
          const SizedBox(height: AppSpacing.md),
          ParkingTimeStatus(
            spot: spot,
            now: now,
            keyPrefix: 'parking.card',
            showEndTime: true,
          ),
        ],
      ],
    );
  }
}

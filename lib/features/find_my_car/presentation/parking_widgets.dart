import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/animated_amount.dart';
import '../domain/parking_spot.dart';
import 'parking_texts.dart';

/// Rebuilds [builder] with the time now, every second while the parking
/// runs. Without an end time, or once it has passed, nothing changes.
class ParkingTicker extends StatefulWidget {
  const ParkingTicker({
    super.key,
    required this.spot,
    required this.clock,
    required this.builder,
  });

  final ParkingSpot spot;
  final DateTime Function() clock;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<ParkingTicker> createState() => _ParkingTickerState();
}

class _ParkingTickerState extends State<ParkingTicker> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(ParkingTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spot.endTime != widget.spot.endTime) _schedule();
  }

  void _schedule() {
    _tick?.cancel();
    _tick = null;
    final spot = widget.spot;
    if (spot.endTime == null || spot.hasEnded(widget.clock())) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (tick) {
      if (widget.spot.hasEnded(widget.clock())) tick.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.clock());
}

/// The time left as a large countdown with a bar of the time remaining, or
/// "Parking time has ended" (FMC-FR-08): text and icon, never colour alone.
/// Only for a spot with an end time.
///
/// Screen readers get the time in words, which changes once a minute.
class ParkingTimeStatus extends StatelessWidget {
  const ParkingTimeStatus({
    super.key,
    required this.spot,
    required this.now,
    required this.keyPrefix,
    this.showEndTime = false,
  });

  final ParkingSpot spot;
  final DateTime now;

  /// Keys: `<prefix>TimeLeft` and `<prefix>Ended`.
  final String keyPrefix;

  /// Whether the end time is shown next to the time left.
  final bool showEndTime;

  /// The part of the parking time, from saving to the end, still ahead.
  static double remainingShare(ParkingSpot spot, DateTime now) {
    final total = spot.endTime!.difference(spot.savedAt).inMilliseconds;
    if (total <= 0) return 0;
    return (spot.remaining(now)!.inMilliseconds / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final end = spot.endTime!;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    if (spot.hasEnded(now)) {
      return Wrap(
        key: Key('${keyPrefix}Ended'),
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xs,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(Icons.timer_off_outlined, color: scheme.error),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  l10n.parkingTimeEnded,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
            ],
          ),
          if (showEndTime)
            Text(
              '${l10n.parkingEndTimeLabel} · ${l10n.parkingDateTime(end, now)}',
              style: muted,
            ),
        ],
      );
    }

    final left = end.difference(now);
    final countdown = l10n.parkingCountdown(left);
    return Column(
      key: Key('${keyPrefix}TimeLeft'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.md,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            EmphasisedValueText(
              text: l10n.parkingTimeLeft(countdown),
              value: countdown,
              semanticsLabel: l10n.parkingTimeLeft(l10n.parkingDuration(left)),
              valueStyle: theme.textTheme.headlineMedium?.copyWith(
                color: scheme.primary,
                // Equal digit widths: the text does not shake each second.
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              style: muted,
            ),
            if (showEndTime) Text(l10n.parkingEndTime(end, now), style: muted),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        // The same information as the text above.
        ExcludeSemantics(
          child: AnimatedValue(
            value: remainingShare(spot, now),
            builder: (context, share) => LinearProgressIndicator(
              value: share,
              minHeight: 6,
              color: scheme.primary,
              backgroundColor: scheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
      ],
    );
  }
}

/// A translated sentence with its [value] in a larger style, wherever the
/// language puts it.
class EmphasisedValueText extends StatelessWidget {
  const EmphasisedValueText({
    super.key,
    required this.text,
    required this.value,
    this.style,
    this.valueStyle,
    this.semanticsLabel,
  });

  final String text;
  final String value;
  final TextStyle? style;
  final TextStyle? valueStyle;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final start = text.indexOf(value);
    return Text.rich(
      TextSpan(
        style: style,
        children: start < 0
            ? [TextSpan(text: text)]
            : [
                TextSpan(text: text.substring(0, start)),
                TextSpan(text: value, style: valueStyle),
                TextSpan(text: text.substring(start + value.length)),
              ],
      ),
      semanticsLabel: semanticsLabel,
    );
  }
}

/// A small pill that confirms a change: it fades and slides in, stays for
/// [visibleFor], and leaves the same way, then calls [onClosed]. Meant to be
/// laid over the page: it moves nothing and lets every tap through.
class ParkingSuccessPill extends StatefulWidget {
  const ParkingSuccessPill({
    super.key,
    required this.message,
    required this.onClosed,
  });

  final String message;
  final VoidCallback onClosed;

  static const Duration visibleFor = Duration(seconds: 2);

  @override
  State<ParkingSuccessPill> createState() => _ParkingSuccessPillState();
}

class _ParkingSuccessPillState extends State<ParkingSuccessPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
  );
  late final Animation<double> _shown = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<Offset> _slide = _shown.drive(
    Tween(begin: const Offset(0, -0.4), end: Offset.zero),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(ParkingSuccessPill.visibleFor, _close);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // With reduced motion it appears and leaves at once (NFR-07).
    _controller.duration = AppMotion.of(context, AppMotion.standard);
    if (_timer!.isActive) _controller.forward();
  }

  Future<void> _close() async {
    await _controller.reverse().orCancel.catchError((Object _) {});
    if (mounted) widget.onClosed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return IgnorePointer(
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _shown,
          alwaysIncludeSemantics: true,
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Material(
              color: scheme.surface,
              elevation: 2,
              shadowColor: theme.cardTheme.shadowColor,
              shape: StadiumBorder(
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(9.5, 6, 14, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle,
                      size: 21,
                      color: AppColorTokens.of(context).success,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        widget.message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                          fontSize: 16.5,
                          fontWeight: AppFontWeights.medium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before "Found" removes the parking and its reminder (FMC-FR-12), so
/// a tap by mistake removes nothing. Returns whether the user confirmed.
Future<bool> confirmParkingFound(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.parkingFoundTitle),
          content: Text(l10n.parkingFoundBody),
          actions: [
            TextButton(
              key: const Key('parking.foundCancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('parking.foundConfirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.parkingFound),
            ),
          ],
        ),
      ) ??
      false;
}

/// Two actions side by side in a compact size; one below the other when
/// the screen is narrow or the text is large. Never under 48 dp high.
class ParkingActionPair extends StatelessWidget {
  const ParkingActionPair({
    super.key,
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  /// The least width for two actions side by side, at the normal text size.
  static const double _minWidth = 280;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ButtonStyle? compact(ButtonStyle? style) => style?.copyWith(
      minimumSize: const WidgetStatePropertyAll(
        Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      textStyle: WidgetStatePropertyAll(
        theme.textTheme.labelLarge?.copyWith(fontSize: 14),
      ),
    );
    return FilledButtonTheme(
      data: FilledButtonThemeData(
        style: compact(theme.filledButtonTheme.style),
      ),
      child: OutlinedButtonTheme(
        data: OutlinedButtonThemeData(
          style: compact(theme.outlinedButtonTheme.style),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            if (constraints.maxWidth < _minWidth * scale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  first,
                  const SizedBox(height: AppSpacing.sm),
                  second,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: first),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: second),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// [child] as its own accessibility node: text that is not inside one is
/// merged into a neighbour (found with TalkBack on Android: the distance
/// and the headings were read as the note field).
class OwnSemantics extends StatelessWidget {
  const OwnSemantics({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, child: child);
}

import 'package:flutter/material.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/location/town.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/open_links.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/station.dart';
import '../domain/station_links.dart';
import 'station_style.dart';
import 'station_texts.dart';

/// One station (FSF-FR-05, FSF-FR-07); when chosen, tinted and with its
/// actions (FSF-FR-06).
class StationCard extends StatefulWidget {
  const StationCard({
    super.key,
    required this.station,
    required this.metres,
    required this.town,
    required this.links,
    required this.selected,
    required this.onSelected,
  });

  final Station station;
  final double metres;

  /// Where [metres] is measured from; `null` is the user.
  final Town? town;
  final LinkOpener links;
  final bool selected;

  /// Gets the card's own context, to bring it into view.
  final ValueChanged<BuildContext> onSelected;

  @override
  State<StationCard> createState() => _StationCardState();
}

class _StationCardState extends State<StationCard> with OpensLinks {
  @override
  String openFailedMessage(AppLocalizations l10n) => l10n.stationOpenFailed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final station = widget.station;
    final selected = widget.selected;
    final accent = station.kind.accent(scheme);
    final container = station.kind.container(scheme);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.35,
    );
    final place = [
      l10n.stationCompany(station),
      if (station.address case final address?) isolated(address),
    ].join(' · ');
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: selected
          ? Color.alphaBlend(container.withValues(alpha: 0.5), scheme.surface)
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: selected
              ? accent.withValues(alpha: 0.55)
              : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                key: Key('station.item.${station.kind.name}.${station.id}'),
                onTap: () {
                  AppHaptics.select();
                  widget.onSelected(context);
                },
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _KindIcon(kind: station.kind),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isolated(station.name),
                              style: theme.textTheme.titleMedium?.copyWith(
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(place, style: muted),
                            const SizedBox(height: AppSpacing.xs),
                            _Distance(
                              text: l10n.stationDistance(
                                widget.metres,
                                widget.town,
                              ),
                              strong: l10n.stationDistanceShort(widget.metres),
                              style: muted,
                              accent: accent,
                            ),
                            if (station.kind == StationKind.charging) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _Points(station: station),
                              if (selected) ...[
                                const SizedBox(height: AppSpacing.sm),
                                _Availability(style: muted),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (selected)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: ContentFade(
                phase: station,
                fadeOnFirstBuild: true,
                child: _actions(context),
              ),
            ),
        ],
      ),
    );
  }

  /// Side by side, unless the card is narrow or the text enlarged.
  Widget _actions(BuildContext context) {
    final theme = Theme.of(context);
    final station = widget.station;
    final navigate = AppPrimaryButton(
      key: const Key('station.navigate'),
      label: AppLocalizations.of(context).finderNavigate,
      icon: Icons.navigation_outlined,
      onPressed: isOpening
          ? null
          : () => navigateWith(
              widget.links,
              waze: station.wazeUri,
              googleMaps: station.googleMapsRouteUri,
            ),
    );
    final search = AppSecondaryButton(
      key: const Key('station.openMaps'),
      label: 'Google Maps',
      icon: Icons.map_outlined,
      onPressed: isOpening
          ? null
          : () => openLink(
              () => widget.links.openWeb(station.googleMapsSearchUri),
            ),
    );
    ButtonStyle compact(ButtonStyle? style) => style!.copyWith(
      minimumSize: const WidgetStatePropertyAll(
        Size.square(AppSizes.minTouchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
    );
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: compact(theme.filledButtonTheme.style),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: compact(theme.outlinedButtonTheme.style),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final needed = scaledText(context, 280);
          return constraints.maxWidth >= needed
              ? Row(
                  children: [
                    Expanded(child: navigate),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: search),
                  ],
                )
              : Column(
                  children: [
                    navigate,
                    const SizedBox(height: AppSpacing.sm),
                    search,
                  ],
                );
        },
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind});

  final StationKind kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: kind.container(scheme),
        borderRadius: BorderRadius.circular(AppRadii.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Icon(
          kind.icon,
          size: 20,
          color: kind.accent(scheme),
          semanticLabel: AppLocalizations.of(context).stationKind(kind),
        ),
      ),
    );
  }
}

/// The whole text, with the number and unit it starts with stronger.
class _Distance extends StatelessWidget {
  const _Distance({
    required this.text,
    required this.strong,
    required this.style,
    required this.accent,
  });

  final String text;
  final String strong;
  final TextStyle? style;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final split = text.startsWith(strong) ? strong.length : 0;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: text.substring(0, split),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: accent, height: 1.3),
          ),
          TextSpan(text: text.substring(split)),
        ],
      ),
      style: style,
    );
  }
}

/// Fast and slow points, apart in icon, text and colour (FSF-FR-07).
class _Points extends StatelessWidget {
  const _Points({required this.station});

  final Station station;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    Widget box(IconData icon, String label, int count, bool isFast) {
      final color = isFast && count > 0
          ? StationKind.charging.accent(scheme)
          : scheme.onSurfaceVariant;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: isFast && count > 0
              ? StationKind.charging.container(scheme)
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    text: '$label ',
                    children: [
                      TextSpan(
                        text: '$count',
                        style: const TextStyle(
                          fontWeight: AppFontWeights.strong,
                        ),
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: l10n.stationPoints(station.fastPoints, station.slowPoints),
      excludeSemantics: true,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          box(Icons.bolt, l10n.stationFastPoints, station.fastPoints, true),
          box(
            Icons.electrical_services,
            l10n.stationSlowPoints,
            station.slowPoints,
            false,
          ),
        ],
      ),
    );
  }
}

class _Availability extends StatelessWidget {
  const _Availability({required this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 1),
        child: Icon(Icons.help_outline, size: 18),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: Text(
          AppLocalizations.of(context).stationAvailability,
          style: style,
        ),
      ),
    ],
  );
}

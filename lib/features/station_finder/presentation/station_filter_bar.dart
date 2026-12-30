import 'package:flutter/material.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../application/station_finder_controller.dart';
import '../domain/station.dart';
import 'station_style.dart';

/// Place, company and fast charging, in one row that scrolls sideways when
/// it is too long. A filter that is on is filled.
class StationFilterBar extends StatelessWidget {
  const StationFilterBar({
    super.key,
    required this.finder,
    required this.onChoosePlace,
    required this.onChooseCompanies,
  });

  final StationFinderController finder;
  final VoidCallback onChoosePlace;
  final VoidCallback onChooseCompanies;

  static double heightOf(BuildContext context) {
    final text = scaledText(context, 20) + AppSpacing.lg;
    return text < AppSizes.minTouchTarget ? AppSizes.minTouchTarget : text;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final town = finder.town;
    final place = town?.name ?? l10n.finderNearMe;
    final companies = finder.companies;
    final company = switch (companies.length) {
      0 => l10n.stationCompanyAll,
      1 => l10n.stationCompanyOne(isolated(companies.single)),
      final count => l10n.stationCompanyCount(count),
    };
    return SizedBox(
      height: heightOf(context),
      child: SingleChildScrollView(
        key: const Key('station.filters'),
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            _FilterPill(
              buttonKey: const Key('finder.place'),
              icon: town == null
                  ? Icons.my_location
                  : Icons.location_city_outlined,
              label: isolated(place),
              semanticsLabel: l10n.finderPlaceLabel(place),
              isOn: town != null,
              opensList: true,
              onPressed: onChoosePlace,
            ),
            const SizedBox(width: AppSpacing.sm),
            _FilterPill(
              buttonKey: const Key('station.companies'),
              icon: Icons.filter_alt_outlined,
              label: company,
              isOn: companies.isNotEmpty,
              opensList: true,
              onPressed: onChooseCompanies,
            ),
            if (finder.kinds.contains(StationKind.charging)) ...[
              const SizedBox(width: AppSpacing.sm),
              ContentFade(
                phase: true,
                fadeOnFirstBuild: true,
                child: _FilterPill(
                  buttonKey: const Key('station.fastOnly'),
                  icon: finder.fastOnly ? Icons.check : Icons.bolt,
                  label: l10n.stationFastOnly,
                  isOn: finder.fastOnly,
                  kind: StationKind.charging,
                  onPressed: () {
                    AppHaptics.select();
                    finder.showFastOnly(!finder.fastOnly);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.isOn,
    required this.onPressed,
    this.semanticsLabel,
    this.opensList = false,
    this.kind = StationKind.fuel,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;

  /// Read instead of [label].
  final String? semanticsLabel;
  final bool isOn;

  /// Opens a list of choices; otherwise it is turned on and off.
  final bool opensList;

  /// Whose colour it takes when it is on.
  final StationKind kind;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = kind.accent(scheme);
    return Semantics(
      container: true,
      button: true,
      selected: opensList ? isOn : null,
      checked: opensList ? null : isOn,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      onTap: onPressed,
      child: TextButton(
        key: buttonKey,
        onPressed: onPressed,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          elevation: const WidgetStatePropertyAll(stationFloatingElevation),
          shadowColor: const WidgetStatePropertyAll(stationShadow),
          backgroundColor: WidgetStatePropertyAll(
            isOn ? kind.container(scheme) : scheme.surface,
          ),
          foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? BorderSide(
                    color: AppColorTokens.of(context).focusRing,
                    width: AppSizes.focusRingWidth,
                  )
                : BorderSide(color: isOn ? accent : scheme.outlineVariant),
          ),
          textStyle: WidgetStatePropertyAll(
            theme.textTheme.bodyMedium?.copyWith(
              height: 1.2,
              fontWeight: isOn ? AppFontWeights.strong : AppFontWeights.medium,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isOn ? accent : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(label, maxLines: 1),
            if (opensList) ...[
              const SizedBox(width: 2),
              Icon(Icons.expand_more, size: 18, color: scheme.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
  }
}

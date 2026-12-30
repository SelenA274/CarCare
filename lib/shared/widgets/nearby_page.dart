import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../location/nearby_controller.dart';
import '../location/town.dart';
import 'app_buttons.dart';
import 'message_banner.dart';
import 'record_widgets.dart';
import 'skeleton.dart';
import 'town_picker.dart';

/// The texts of a [NearbyPage] that name what is searched for.
typedef NearbyTexts = ({
  String loading,
  String loadFailed,
  String locationWhy,
  String locationDenied,
  String locationOff,
});

/// Everything around the results of a [NearbyController]: loading, the
/// explanation before the location permission, no permission, no location
/// and a file that cannot be read.
class NearbyPage extends StatelessWidget {
  const NearbyPage({
    super.key,
    required this.finder,
    required this.texts,
    required this.towns,
    required this.onChooseTown,
    required this.results,
    this.header,
  });

  final NearbyController finder;
  final NearbyTexts texts;

  /// The towns to choose from, once the file was read.
  final List<Town> Function() towns;
  final VoidCallback onChooseTown;
  final WidgetBuilder results;

  /// What is searched for; shown above a question about the location.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const gap = SizedBox(height: AppSpacing.lg);
    final top = [
      if (header case final header?) ...[header, gap],
    ];
    final chooseTown = AppSecondaryButton(
      key: const Key('finder.chooseTown'),
      label: l10n.finderChooseTown,
      icon: Icons.location_city_outlined,
      onPressed: onChooseTown,
    );

    switch (finder.phase) {
      case FinderPhase.loading:
        return _Page(
          children: [
            SkeletonCards(
              key: const Key('finder.loading'),
              semanticsLabel: texts.loading,
              items: 5,
            ),
          ],
        );
      case FinderPhase.loadFailed:
        return _Page(
          children: [
            MessageBanner.error(
              key: const Key('finder.loadFailed'),
              message: texts.loadFailed,
            ),
            gap,
            AppSecondaryButton(
              key: const Key('finder.retryLoad'),
              label: l10n.commonRetry,
              icon: Icons.refresh,
              onPressed: finder.start,
            ),
          ],
        );
      case FinderPhase.explainLocation:
        return _Page(
          children: [
            ...top,
            MessageBanner.info(
              key: const Key('finder.explainLocation'),
              message: texts.locationWhy,
              icon: Icons.my_location,
            ),
            gap,
            AppPrimaryButton(
              key: const Key('finder.allowLocation'),
              label: l10n.finderLocationAllow,
              icon: Icons.my_location,
              onPressed: finder.allowLocation,
            ),
            const SizedBox(height: AppSpacing.sm),
            chooseTown,
          ],
        );
      case FinderPhase.locationTimedOut:
        return _Page(
          children: [
            ...top,
            MessageBanner.error(
              key: const Key('finder.locationTimeout'),
              message: l10n.finderLocationTimeout,
            ),
            gap,
            AppPrimaryButton(
              key: const Key('finder.retryLocation'),
              label: l10n.commonRetry,
              icon: Icons.refresh,
              onPressed: finder.showNearMe,
            ),
            const SizedBox(height: AppSpacing.sm),
            chooseTown,
          ],
        );
      case FinderPhase.locationBlocked:
        return TownSearch(
          towns: towns(),
          onChosen: finder.showTown,
          header: [
            ...top,
            MessageBanner.info(
              key: const Key('finder.locationBlocked'),
              message: finder.isLocationOff
                  ? texts.locationOff
                  : texts.locationDenied,
              icon: Icons.location_off_outlined,
            ),
            gap,
            AppSecondaryButton(
              key: const Key('finder.openSettings'),
              label: l10n.finderOpenSettings,
              icon: Icons.settings_outlined,
              onPressed: finder.openLocationSettings,
            ),
            gap,
          ],
        );
      case FinderPhase.results:
        return results(context);
    }
  }
}

/// A short page: message and actions.
class _Page extends StatelessWidget {
  const _Page({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppSpacing.page),
    children: [
      ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

/// The search area now; opens the list of towns.
class PlaceButton extends StatelessWidget {
  const PlaceButton({
    super.key,
    required this.town,
    required this.onPressed,
    this.compact = false,
  });

  final Town? town;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final place = town?.name ?? l10n.finderNearMe;
    return SelectorButton(
      buttonKey: const Key('finder.place'),
      icon: town == null ? Icons.my_location : Icons.location_city_outlined,
      text: isolated(place),
      semanticsLabel: l10n.finderPlaceLabel(place),
      compact: compact,
      onPressed: onPressed,
    );
  }
}

/// A button that shows a choice and opens the list to change it.
class SelectorButton extends StatelessWidget {
  const SelectorButton({
    super.key,
    required this.buttonKey,
    required this.icon,
    required this.text,
    required this.onPressed,
    this.semanticsLabel,
    this.compact = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String text;
  final VoidCallback onPressed;

  /// Read instead of [text].
  final String? semanticsLabel;

  /// With less space around the text, for two buttons in a row.
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticsLabel ?? text,
    excludeSemantics: true,
    onTap: onPressed,
    child: OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: compact
          ? OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            )
          : null,
      child: Row(
        children: [
          Icon(icon),
          SizedBox(width: compact ? AppSpacing.sm : AppSpacing.md),
          Expanded(child: Text(text)),
          const Icon(Icons.expand_more),
        ],
      ),
    ),
  );
}

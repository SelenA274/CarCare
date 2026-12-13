import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'theme_preference.dart';

/// Compact appearance selector: System / Light / Dark (Design System V1).
///
/// Placed in the existing Phase 1 screens (SCR-01 header and the SCR-02
/// app bar). It is not a settings screen; SCR-13 arrives in Milestone 2.
class ThemeModeButton extends StatelessWidget {
  const ThemeModeButton({super.key, this.color});

  /// Icon colour, for use on the dark hero header.
  final Color? color;

  static IconData iconFor(ThemePreference p) => switch (p) {
    ThemePreference.system => Icons.brightness_auto_outlined,
    ThemePreference.light => Icons.light_mode_outlined,
    ThemePreference.dark => Icons.dark_mode_outlined,
  };

  static String labelFor(AppLocalizations l10n, ThemePreference p) =>
      switch (p) {
        ThemePreference.system => l10n.appearanceSystem,
        ThemePreference.light => l10n.appearanceLight,
        ThemePreference.dark => l10n.appearanceDark,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ThemeControllerScope.of(context);
    final current = controller.preference;

    return PopupMenuButton<ThemePreference>(
      key: const Key('appearance.button'),
      // The tooltip is also the screen-reader label and names the current
      // choice, e.g. "Appearance: Dark".
      tooltip: l10n.appearanceTooltip(labelFor(l10n, current)),
      icon: Icon(iconFor(current), color: color),
      initialValue: current,
      onSelected: controller.setPreference,
      itemBuilder: (context) => [
        for (final option in ThemePreference.values)
          PopupMenuItem<ThemePreference>(
            key: Key('appearance.option.${option.name}'),
            value: option,
            child: Semantics(
              selected: option == current,
              child: Row(
                children: [
                  Icon(iconFor(option)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(labelFor(l10n, option))),
                  if (option == current)
                    Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

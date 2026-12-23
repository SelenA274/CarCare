import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme_tokens.dart';

/// The four pages of the bottom bar. "Add" is an action, not a page.
enum MainTab { home, myCar, services, account }

/// The fixed bottom bar: Home, My car, Add, Services, My account.
///
/// Icons only; every icon has a tooltip, which is also its screen-reader
/// label. The order follows the layout direction, so it starts on the right
/// in Hebrew, and Add stays in the centre.
class MainNavBar extends StatelessWidget {
  const MainNavBar({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onAdd,
  });

  final MainTab current;
  final ValueChanged<MainTab> onSelect;
  final VoidCallback onAdd;

  static const double height = 68;
  static const Size _buttonSize = Size(56, AppSizes.minTouchTarget);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.button),
    );

    Widget tab(MainTab tab, IconData icon, IconData selectedIcon, String name) {
      final selected = tab == current;
      return Expanded(
        child: Center(
          child: MergeSemantics(
            child: Semantics(
              selected: selected,
              child: IconButton(
                key: Key('nav.${tab.name}'),
                tooltip: name,
                icon: Icon(selected ? selectedIcon : icon),
                style: IconButton.styleFrom(
                  minimumSize: _buttonSize,
                  shape: shape,
                  foregroundColor: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  backgroundColor: selected ? scheme.primaryContainer : null,
                ),
                onPressed: () => onSelect(tab),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      key: const Key('nav.bar'),
      color: scheme.surface,
      shape: Border(top: BorderSide(color: scheme.outlineVariant)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              tab(MainTab.home, Icons.home_outlined, Icons.home, l10n.navHome),
              tab(
                MainTab.myCar,
                Icons.directions_car_outlined,
                Icons.directions_car,
                l10n.navMyCar,
              ),
              Expanded(
                child: Center(
                  child: IconButton.filled(
                    key: const Key('nav.add'),
                    tooltip: l10n.navAdd,
                    icon: const Icon(Icons.add),
                    style: IconButton.styleFrom(
                      minimumSize: _buttonSize,
                      shape: shape,
                      // The app's icon theme would make it grey on blue.
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: onAdd,
                  ),
                ),
              ),
              tab(
                MainTab.services,
                Icons.grid_view_outlined,
                Icons.grid_view_rounded,
                l10n.navServices,
              ),
              tab(
                MainTab.account,
                Icons.person_outline,
                Icons.person,
                l10n.navAccount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

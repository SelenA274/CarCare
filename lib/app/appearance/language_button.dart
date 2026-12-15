import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'language_preference.dart';

/// Compact interface-language selector: עברית / English.
///
/// Placed next to the appearance button (SCR-01 header, SCR-02 app bar),
/// where the app's preferences live until SCR-13 exists. Each language is
/// named in itself, so it can be found whatever language is shown. The
/// change applies at once to every screen and is remembered.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key, this.color});

  /// Icon colour, for use on the dark hero header.
  final Color? color;

  static String nameOf(AppLocalizations l10n, String languageCode) =>
      languageCode == 'he' ? l10n.languageHebrew : l10n.languageEnglish;

  @override
  Widget build(BuildContext context) {
    final controller = LanguageControllerScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final current = controller.locale.languageCode;

    return PopupMenuButton<String>(
      key: const Key('language.button'),
      // Also the screen-reader label; names the current language.
      tooltip: l10n.languageTooltip(nameOf(l10n, current)),
      icon: Icon(Icons.translate, color: color),
      initialValue: current,
      onSelected: controller.setLanguage,
      itemBuilder: (context) => [
        for (final code in const ['he', 'en'])
          PopupMenuItem<String>(
            key: Key('language.option.$code'),
            value: code,
            child: Semantics(
              selected: code == current,
              child: Row(
                children: [
                  Expanded(
                    // Each name in its own direction (e.g. "English" stays
                    // LTR in the Hebrew menu).
                    child: Text(
                      nameOf(l10n, code),
                      textDirection: code == 'he'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                  ),
                  if (code == current)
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

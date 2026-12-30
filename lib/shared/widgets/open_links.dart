import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../links/link_opener.dart';
import 'result_snack_bar.dart';

/// Opens links of a place in other apps, one at a time, and explains when
/// one does not open (GRF-FR-11, FSF-FR-10, FSF-FR-11).
mixin OpensLinks<T extends StatefulWidget> on State<T> {
  bool _isOpening = false;
  bool get isOpening => _isOpening;

  /// Shown when the other app did not open.
  String openFailedMessage(AppLocalizations l10n);

  Future<void> openLink(Future<LinkResult> Function() open) async {
    if (_isOpening) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isOpening = true);
    final result = await open();
    if (!mounted) return;
    setState(() => _isOpening = false);
    switch (result) {
      case LinkResult.opened:
        break;
      case LinkResult.offline:
        showResultSnackBar(
          messenger,
          key: const Key('finder.offline'),
          message: l10n.finderOffline,
          success: false,
        );
      case LinkResult.failed:
        showResultSnackBar(
          messenger,
          key: const Key('finder.openFailed'),
          message: openFailedMessage(l10n),
          success: false,
        );
    }
  }

  /// Asks for Waze or Google Maps, then opens the route.
  Future<void> navigateWith(
    LinkOpener links, {
    required Uri waze,
    required Uri googleMaps,
  }) async {
    final uri = await showModalBottomSheet<Uri>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        key: const Key('finder.navigateSheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context).finderNavigateWith,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final (key, name, uri) in [
              ('finder.waze', 'Waze', waze),
              ('finder.googleMaps', 'Google Maps', googleMaps),
            ])
              ListTile(
                key: Key(key),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.navigation_outlined),
                title: Text(name),
                onTap: () => Navigator.of(context).pop(uri),
              ),
          ],
        ),
      ),
    );
    if (uri != null && mounted) await openLink(() => links.openWeb(uri));
  }
}

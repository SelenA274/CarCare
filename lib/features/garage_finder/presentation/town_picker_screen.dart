import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../domain/garage_directory.dart';
import '../domain/repair_shop.dart';
import 'widgets.dart';

/// The user's choice of a search area; no [town] means "near me".
typedef PlaceChoice = ({Town? town});

/// Chooses the search area: a town, or back to "near me" (GRF-FR-04).
class TownPickerScreen extends StatelessWidget {
  const TownPickerScreen({super.key, required this.directory});

  final GarageDirectory directory;

  static Route<PlaceChoice> route(GarageDirectory directory) =>
      MaterialPageRoute<PlaceChoice>(
        builder: (_) => TownPickerScreen(directory: directory),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void choose(Town? town) => Navigator.of(context).pop((town: town));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.finderChooseTown)),
      body: SafeArea(
        child: TownSearch(
          directory: directory,
          onChosen: choose,
          header: [
            AppSecondaryButton(
              key: const Key('finder.nearMe'),
              label: l10n.finderNearMe,
              icon: Icons.my_location,
              onPressed: () => choose(null),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}

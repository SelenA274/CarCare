import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../location/town.dart';
import 'app_buttons.dart';
import 'record_widgets.dart';

/// The user's choice of a search area; no [town] means "near me".
typedef PlaceChoice = ({Town? town});

/// Chooses the search area: a town, or back to "near me" (GRF-FR-04,
/// FSF-FR-12).
class TownPickerScreen extends StatelessWidget {
  const TownPickerScreen({super.key, required this.towns});

  final List<Town> towns;

  static Route<PlaceChoice> route(List<Town> towns) =>
      MaterialPageRoute<PlaceChoice>(
        builder: (_) => TownPickerScreen(towns: towns),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void choose(Town? town) => Navigator.of(context).pop((town: town));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.finderChooseTown)),
      body: SafeArea(
        child: TownSearch(
          towns: towns,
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

/// A scrolling page: [header], a search field and the matching towns
/// (GRF-FR-04, FSF-FR-12).
class TownSearch extends StatefulWidget {
  const TownSearch({
    super.key,
    required this.towns,
    required this.onChosen,
    this.header = const [],
  });

  final List<Town> towns;
  final ValueChanged<Town> onChosen;
  final List<Widget> header;

  @override
  State<TownSearch> createState() => _TownSearchState();
}

class _TownSearchState extends State<TownSearch> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final towns = widget.towns.matching(_query.text);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.page),
          sliver: SliverToBoxAdapter(
            child: ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...widget.header,
                  TextField(
                    key: const Key('finder.townSearch'),
                    controller: _query,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: l10n.finderTownSearch,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (towns.isEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.finderTownNone,
                      key: const Key('finder.townNone'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: towns.length,
          itemBuilder: (context, index) => ContentWidth(
            child: ListTile(
              key: Key('finder.town.${towns[index].name}'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.page,
              ),
              leading: const Icon(Icons.location_city_outlined),
              title: Text(isolated(towns[index].name)),
              onTap: () => widget.onChosen(towns[index]),
            ),
          ),
        ),
        const SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.page)),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/garage_directory.dart';
import '../domain/repair_shop.dart';

/// Source, licence credit and date of the data (GRF-FR-02).
class GarageDataSource extends StatelessWidget {
  const GarageDataSource({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Text(
      l10n.finderSource(l10n.formatDate(date)),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// A scrolling page: [header], a search field and the matching towns
/// (GRF-FR-04).
class TownSearch extends StatefulWidget {
  const TownSearch({
    super.key,
    required this.directory,
    required this.onChosen,
    this.header = const [],
  });

  final GarageDirectory directory;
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
    final towns = widget.directory.townsMatching(_query.text);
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

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/nearby_page.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/town_picker.dart';
import '../application/garage_finder_controller.dart';
import '../domain/garage_directory.dart';
import '../domain/repair_shop.dart';
import 'garage_details_screen.dart';
import 'garage_finder_messages.dart';
import 'widgets.dart';

/// Garages and vehicle test centres near the user or in a town
/// (GRF-SCR-01). The list and the filters work without internet.
class GarageFinderScreen extends StatefulWidget {
  const GarageFinderScreen({super.key, required this.services});

  final GarageFinderServices services;

  static Route<void> route(GarageFinderServices services) =>
      MaterialPageRoute<void>(
        builder: (_) => GarageFinderScreen(services: services),
      );

  @override
  State<GarageFinderScreen> createState() => _GarageFinderScreenState();
}

class _GarageFinderScreenState extends State<GarageFinderScreen> {
  late final GarageFinderController _finder = GarageFinderController(
    widget.services,
  )..start();
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => _finder.onResumed(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _finder.dispose();
    super.dispose();
  }

  Future<void> _choosePlace() async {
    final choice = await Navigator.of(context)
        .push(TownPickerScreen.route(_finder.directory!.towns));
    if (choice == null || !mounted) return;
    final town = choice.town;
    town == null ? await _finder.showNearMe() : _finder.showTown(town);
  }

  void _open(RepairShop shop) => Navigator.of(context).push(
    GarageDetailsScreen.route(
      shop: shop,
      dataDate: _finder.directory!.date,
      links: widget.services.links,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).finderTitle)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _finder,
        builder: (context, _) => _body(context),
      ),
    ),
  );

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kinds = _KindSwitch(kind: _finder.kind, onChanged: _finder.showKind);
    return NearbyPage(
      finder: _finder,
      texts: (
        loading: l10n.finderLoading,
        loadFailed: l10n.finderLoadFailed,
        locationWhy: l10n.finderLocationWhy,
        locationDenied: l10n.finderLocationDenied,
        locationOff: l10n.finderLocationOff,
      ),
      towns: () => _finder.directory!.towns,
      onChooseTown: _choosePlace,
      header: kinds,
      results: (context) => _results(context, kinds),
    );
  }

  Widget _results(BuildContext context, Widget kinds) {
    final results = _finder.results;
    final showFilter = _finder.kind == ShopKind.garage;
    return CustomScrollView(
      key: const Key('finder.results'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          sliver: SliverToBoxAdapter(
            child: ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Inset(child: kinds),
                  const SizedBox(height: AppSpacing.md),
                  _Inset(
                    child: PlaceButton(
                      town: _finder.town,
                      onPressed: _choosePlace,
                    ),
                  ),
                  if (showFilter) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _GroupFilter(
                      selected: _finder.groups,
                      onToggle: _finder.toggleGroup,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  _Inset(
                    child: GarageDataSource(date: _finder.directory!.date),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (results.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            sliver: SliverToBoxAdapter(
              child: ContentWidth(child: _empty(context)),
            ),
          )
        else
          // Built while scrolling, up to the last result (GRF-FR-13).
          SliverList.builder(
            itemCount: results.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                0,
                AppSpacing.page,
                AppSpacing.md,
              ),
              child: ContentWidth(
                child: _ShopCard(result: results[index], onOpen: _open),
              ),
            ),
          ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filtered =
        _finder.kind == ShopKind.garage && _finder.groups.isNotEmpty;
    final town = isolated(_finder.town?.name ?? l10n.finderNearMe);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RecordsEmptyState(
          key: const Key('finder.empty'),
          icon: Icons.search_off,
          title: l10n.finderEmptyTitle,
          body: filtered
              ? l10n.finderEmptyFiltered(town)
              : _finder.kind == ShopKind.garage
              ? l10n.finderEmptyGarages(town)
              : l10n.finderEmptyTestCentres(town),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (filtered) ...[
          AppPrimaryButton(
            key: const Key('finder.clearFilter'),
            label: l10n.finderClearFilter,
            icon: Icons.filter_alt_off_outlined,
            onPressed: _finder.clearGroups,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppSecondaryButton(
          key: const Key('finder.otherTown'),
          label: l10n.finderOtherTown,
          icon: Icons.location_city_outlined,
          onPressed: _choosePlace,
        ),
      ],
    );
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    child: child,
  );
}

/// Garages or test centres (GRF-FR-07).
class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.kind, required this.onChanged});

  final ShopKind kind;
  final ValueChanged<ShopKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<ShopKind>(
      key: const Key('finder.kind'),
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(
          Size.fromHeight(AppSizes.minTouchTarget),
        ),
      ),
      segments: [
        ButtonSegment(
          value: ShopKind.garage,
          label: Text(l10n.finderKindGarages, textAlign: TextAlign.center),
        ),
        ButtonSegment(
          value: ShopKind.testCentre,
          label: Text(l10n.finderKindTestCentres, textAlign: TextAlign.center),
        ),
      ],
      selected: {kind},
      onSelectionChanged: (selection) => onChanged(selection.single),
    );
  }
}

/// The eight repair groups; one or more (GRF-FR-06). A chosen group also
/// has a check mark.
class _GroupFilter extends StatelessWidget {
  const _GroupFilter({required this.selected, required this.onToggle});

  final Set<RepairGroup> selected;
  final ValueChanged<RepairGroup> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.finderFilterLabel,
      child: SingleChildScrollView(
        key: const Key('finder.filter'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        child: Row(
          children: [
            for (final group in RepairGroup.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                child: FilterChip(
                  key: Key('finder.group.${group.name}'),
                  label: Text(l10n.repairGroup(group)),
                  selected: selected.contains(group),
                  onSelected: (_) => onToggle(group),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One business: name, address, town and the approximate distance
/// (GRF-FR-08).
class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.result, required this.onOpen});

  final ShopResult result;
  final ValueChanged<RepairShop> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final (:shop, :metres) = result;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AppCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            key: Key('finder.shop.${shop.id}'),
            onTap: () => onOpen(shop),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isolated(shop.name),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(isolated(shop.fullAddress), style: muted),
                        if (metres != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(l10n.shopDistance(metres), style: muted),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

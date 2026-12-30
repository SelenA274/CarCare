import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/location/town.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/nearby_page.dart';
import '../../../shared/widgets/open_links.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/town_picker.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/station_finder_controller.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';
import '../domain/station_links.dart';
import 'company_filter_sheet.dart';
import 'station_map.dart';
import 'station_texts.dart';

/// Fuel stations and charging sites near the user or a town, on a map and
/// in a list below it (FSF-SCR-01). The list and the filters work without
/// internet.
class StationFinderScreen extends StatefulWidget {
  const StationFinderScreen({
    super.key,
    required this.services,
    this.vehicle,
    this.tileProvider,
  });

  final StationFinderServices services;

  /// The type of the selected vehicle; `null` without one.
  final VehicleType? vehicle;

  /// Map tiles in tests; OpenStreetMap otherwise.
  final TileProvider? tileProvider;

  static Route<void> route(
    StationFinderServices services, {
    VehicleType? vehicle,
  }) => MaterialPageRoute<void>(
    builder: (_) => StationFinderScreen(services: services, vehicle: vehicle),
  );

  @override
  State<StationFinderScreen> createState() => _StationFinderScreenState();
}

class _StationFinderScreenState extends State<StationFinderScreen> {
  late final StationFinderController _finder = StationFinderController(
    widget.services,
    vehicle: widget.vehicle,
  )..start();
  late final AppLifecycleListener _lifecycle;
  final ScrollController _scroll = ScrollController();
  final GlobalKey _filters = GlobalKey();

  /// The map background could not be loaded (FSF-FR-14).
  bool _mapUnavailable = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _finder.onResumed());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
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

  Future<void> _chooseCompanies() async {
    final chosen = await showCompanyFilter(
      context,
      companies: _finder.directory!.companies(_finder.kinds),
      selected: _finder.companies,
    );
    if (chosen != null && mounted) _finder.showCompanies(chosen);
  }

  /// Shows the station first in the list, right below the map.
  void _selectOnMap(Station station) {
    _finder.select(station, onMap: true);
    final filters = _filters.currentContext?.size?.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (filters ?? position.pixels).clamp(0, position.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stationTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _finder,
          builder: (context, _) => NearbyPage(
            finder: _finder,
            texts: (
              loading: l10n.stationLoading,
              loadFailed: l10n.stationLoadFailed,
              locationWhy: l10n.stationLocationWhy,
              locationDenied: l10n.stationLocationDenied,
              locationOff: l10n.stationLocationOff,
            ),
            towns: () => _finder.directory!.towns,
            onChooseTown: _choosePlace,
            header: _kinds(),
            results: _results,
          ),
        ),
      ),
    );
  }

  Widget _kinds() =>
      _KindChoice(kinds: _finder.kinds, onChanged: _finder.showKinds);

  Widget _results(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final selected = _finder.selected;
      final results = selected != null && _finder.selectedOnMap
          ? [
              _finder.results.firstWhere((r) => r.station == selected),
              for (final result in _finder.results)
                if (result.station != selected) result,
            ]
          : _finder.results;
      final source = _Inset(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _Source(directory: _finder.directory!),
        ),
      );
      return CustomScrollView(
        key: const Key('station.results'),
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
            child: KeyedSubtree(
              key: _filters,
              child: _Inset(child: _filterArea(context)),
            ),
          ),
          if (_mapUnavailable)
            SliverToBoxAdapter(child: _Inset(child: _noMap(context)))
          else
            // Stays while the list scrolls, so a station chosen there is
            // seen on the map.
            SliverPersistentHeader(
              pinned: true,
              delegate: _MapHeader(
                height: (constraints.maxHeight * 0.36).clamp(150, 300),
                child: _Inset(child: _map()),
              ),
            ),
          SliverToBoxAdapter(child: source),
          if (results.isEmpty)
            SliverToBoxAdapter(child: _Inset(child: _empty(context)))
          else ...[
            // Built while scrolling, up to the last station (FSF-FR-05).
            SliverList.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final (:station, :metres) = results[index];
                return _Inset(
                  key: ValueKey(station),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _StationCard(
                      station: station,
                      metres: metres,
                      town: _finder.town,
                      links: widget.services.links,
                      selected: station == selected,
                      onSelected: () => _finder.select(station, onMap: false),
                    ),
                  ),
                );
              },
            ),
            SliverToBoxAdapter(child: source),
          ],
        ],
      );
    },
  );

  Widget _filterArea(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final companies = _finder.companies;
    // Side by side, unless the text is enlarged.
    final inRow = MediaQuery.textScalerOf(context).scale(1) <= 1.2;
    final place = PlaceButton(
      town: _finder.town,
      onPressed: _choosePlace,
      compact: inRow,
    );
    final company = SelectorButton(
      buttonKey: const Key('station.companies'),
      icon: Icons.filter_alt_outlined,
      text: switch (companies.length) {
        0 => l10n.stationCompanyAll,
        1 => l10n.stationCompanyOne(isolated(companies.single)),
        final count => l10n.stationCompanyCount(count),
      },
      onPressed: _chooseCompanies,
      compact: inRow,
    );
    const gap = SizedBox(height: AppSpacing.sm);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _kinds(),
          gap,
          if (inRow)
            Row(
              children: [
                Expanded(child: place),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: company),
              ],
            )
          else ...[
            place,
            gap,
            company,
          ],
          if (_finder.kinds.contains(StationKind.charging)) ...[
            gap,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                key: const Key('station.fastOnly'),
                label: Text(l10n.stationFastOnly),
                selected: _finder.fastOnly,
                onSelected: _finder.showFastOnly,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _map() => StationMap(
    results: _finder.results,
    origin: _finder.origin,
    showYou: _finder.town == null,
    selected: _finder.selected,
    onSelected: _selectOnMap,
    onUnavailable: () => setState(() => _mapUnavailable = true),
    tileProvider: widget.tileProvider,
  );

  Widget _noMap(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MessageBanner.info(
            key: const Key('station.mapOffline'),
            message: l10n.stationMapOffline,
            icon: Icons.map_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppSecondaryButton(
            key: const Key('station.retryMap'),
            label: l10n.commonRetry,
            icon: Icons.refresh,
            onPressed: () => setState(() => _mapUnavailable = false),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RecordsEmptyState(
          key: const Key('station.empty'),
          icon: Icons.search_off,
          title: l10n.finderEmptyTitle,
          body: l10n.stationEmpty,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          key: const Key('station.clearFilter'),
          label: l10n.finderClearFilter,
          icon: Icons.filter_alt_off_outlined,
          onPressed: _finder.clearFilter,
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _Inset extends StatelessWidget {
  const _Inset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    child: ContentWidth(child: child),
  );
}

/// The pinned map, on the page's background.
class _MapHeader extends SliverPersistentHeaderDelegate {
  const _MapHeader({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: child,
    ),
  );

  @override
  bool shouldRebuild(_MapHeader oldDelegate) => true;
}

/// Fuel, charging or both; at least one (FSF-FR-03).
class _KindChoice extends StatelessWidget {
  const _KindChoice({required this.kinds, required this.onChanged});

  final Set<StationKind> kinds;
  final ValueChanged<Set<StationKind>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.stationKindsLabel,
      child: SegmentedButton<StationKind>(
        key: const Key('station.kinds'),
        multiSelectionEnabled: true,
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(
            Size.fromHeight(AppSizes.minTouchTarget),
          ),
        ),
        segments: [
          ButtonSegment(
            value: StationKind.fuel,
            icon: Icon(StationKind.fuel.icon),
            label: Text(l10n.stationKindFuel),
          ),
          ButtonSegment(
            value: StationKind.charging,
            icon: Icon(StationKind.charging.icon),
            label: Text(l10n.stationKindCharging),
          ),
        ],
        selected: kinds,
        onSelectionChanged: onChanged,
      ),
    );
  }
}

/// Sources, licence credit and dates of the data (FSF-FR-02).
class _Source extends StatelessWidget {
  const _Source({required this.directory});

  final StationDirectory directory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(context).stationSources(directory),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// One station (FSF-FR-05, FSF-FR-07); when chosen, with a frame and its
/// actions (FSF-FR-06).
class _StationCard extends StatefulWidget {
  const _StationCard({
    required this.station,
    required this.metres,
    required this.town,
    required this.links,
    required this.selected,
    required this.onSelected,
  });

  final Station station;
  final double metres;

  /// Where [metres] is measured from; `null` is the user.
  final Town? town;
  final LinkOpener links;
  final bool selected;
  final VoidCallback onSelected;

  @override
  State<_StationCard> createState() => _StationCardState();
}

class _StationCardState extends State<_StationCard> with OpensLinks {
  @override
  String openFailedMessage(AppLocalizations l10n) => l10n.stationOpenFailed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final station = widget.station;
    final id = '${station.kind.name}.${station.id}';
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final isCharging = station.kind == StationKind.charging;
    final lines = [
      (l10n.stationCompany(station), theme.textTheme.bodyMedium),
      if (station.address case final address?) (isolated(address), muted),
      if (isCharging)
        (
          l10n.stationPoints(station.fastPoints, station.slowPoints),
          theme.textTheme.bodyMedium,
        ),
      (l10n.stationDistance(widget.metres, widget.town), muted),
      if (isCharging && widget.selected) (l10n.stationAvailability, muted),
    ];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: widget.selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.card),
              side: BorderSide(color: scheme.primary, width: 3),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              selected: widget.selected,
              child: InkWell(
                key: Key('station.item.$id'),
                onTap: widget.onSelected,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        station.kind.icon,
                        color: scheme.primary,
                        semanticLabel: l10n.stationKind(station.kind),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isolated(station.name),
                              style: theme.textTheme.titleMedium,
                            ),
                            for (final (text, style) in lines) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(text, style: style),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (widget.selected)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  AppPrimaryButton(
                    key: const Key('station.navigate'),
                    label: l10n.finderNavigate,
                    icon: Icons.navigation_outlined,
                    onPressed: isOpening
                        ? null
                        : () => navigateWith(
                            widget.links,
                            waze: station.wazeUri,
                            googleMaps: station.googleMapsRouteUri,
                          ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppSecondaryButton(
                    key: const Key('station.openMaps'),
                    label: 'Google Maps',
                    icon: Icons.map_outlined,
                    onPressed: isOpening
                        ? null
                        : () => openLink(
                            () => widget.links.openWeb(
                              station.googleMapsSearchUri,
                            ),
                          ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

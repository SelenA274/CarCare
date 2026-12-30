import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/location/nearby_controller.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/map_parts.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/nearby_page.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/town_picker.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/station_finder_controller.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';
import 'company_filter_sheet.dart';
import 'station_card.dart';
import 'station_filter_bar.dart';
import 'station_kind_selector.dart';
import 'station_map.dart';
import 'station_sources.dart';
import 'station_style.dart';
import 'station_texts.dart';

/// Fuel stations and charging sites near the user or a town (FSF-SCR-01):
/// a map that fills the screen, the filters over it, and the list in a
/// sheet that is pulled up. The list and the filters work without internet.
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
  final DraggableScrollableController _sheet = DraggableScrollableController();
  final GlobalKey<StationMapState> _map = GlobalKey();

  /// The list's own controller, given by the sheet.
  ScrollController? _list;

  /// Set by every layout of the results.
  late _SheetLayout _layout;
  List<StationResult> _shown = const [];

  /// The map background could not be loaded (FSF-FR-14).
  bool _mapUnavailable = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _finder.onResumed());
    _finder.addListener(_onFinder);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _finder.dispose();
    _sheet.dispose();
    super.dispose();
  }

  /// New results start at the top; "no results" is shown at once.
  void _onFinder() {
    if (identical(_shown, _finder.results)) return;
    _shown = _finder.results;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToTop();
      if (_shown.isEmpty) _raiseSheet();
    });
  }

  double get _sheetSize => _sheet.isAttached ? _sheet.size : _layout.initial;

  void _moveSheet(double size) {
    if (!_sheet.isAttached) return;
    if (AppMotion.isReduced(context)) {
      _sheet.jumpTo(size);
    } else {
      _sheet.animateTo(size, duration: AppMotion.theme, curve: AppMotion.enter);
    }
  }

  /// At least half open.
  void _raiseSheet() {
    if (_sheetSize < _layout.half - 0.01) _moveSheet(_layout.half);
  }

  void _scrollToTop() {
    final list = _list;
    if (list != null && list.hasClients) list.jumpTo(0);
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

  /// Shows the station first in the list, with the sheet half open.
  void _selectOnMap(Station station) {
    _finder.select(station, onMap: true);
    _raiseSheet();
    _scrollToTop();
  }

  /// Uncovers the map, and keeps the station's card in view.
  void _selectInList(Station station, BuildContext card) {
    _finder.select(station, onMap: false);
    if (!_mapUnavailable && _sheetSize > _layout.half + 0.01) {
      _moveSheet(_layout.half);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!card.mounted) return;
      Scrollable.ensureVisible(
        card,
        duration: AppMotion.of(card, AppMotion.theme),
        curve: AppMotion.enter,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stationTitle)),
      body: ListenableBuilder(
        listenable: _finder,
        builder: (context, _) => SafeArea(
          // The list and the map reach the bottom edge.
          bottom: _finder.phase != FinderPhase.results,
          child: ContentFade(
            phase: _finder.phase,
            child: NearbyPage(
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
      ),
    );
  }

  Widget _kinds() =>
      StationKindSelector(kinds: _finder.kinds, onChanged: _finder.showKinds);

  Widget _results(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = _layout = _SheetLayout.of(
        context,
        constraints.biggest,
        nearest: _nearest(context),
        startOpen:
            _mapUnavailable || MediaQuery.accessibleNavigationOf(context),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          ListenableBuilder(
            listenable: _sheet,
            // Not read or focused while the list covers it.
            builder: (context, map) => ExcludeSemantics(
              excluding: _sheetSize > layout.half + 0.05,
              child: map,
            ),
            child: _mapUnavailable ? const _NoMap() : _stationMap(),
          ),
          if (!_mapUnavailable)
            _OnMap(
              sheet: _sheet,
              size: () => _sheetSize,
              layout: layout,
              town: _finder.town?.name,
              onRecenter: () => _map.currentState?.recenter(),
              onSources: () => showStationSources(context, _finder.directory!),
            ),
          _filterArea(context, layout),
          _listSheet(layout),
        ],
      );
    },
  );

  String? _nearest(BuildContext context) {
    if (_finder.results.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    return l10n.stationNearest(
      l10n.stationDistance(_finder.results.first.metres, _finder.town),
    );
  }

  Widget _stationMap() => StationMap(
    key: _map,
    results: _finder.results,
    origin: _finder.origin,
    showYou: _finder.town == null,
    selected: _finder.selected,
    covered: ({required afterSelection}) => EdgeInsets.only(
      top: _layout.filters,
      bottom:
          _layout.height *
          (afterSelection ? _layout.half : math.min(_sheetSize, _layout.half)),
    ),
    onSelected: _selectOnMap,
    onUnavailable: () {
      setState(() => _mapUnavailable = true);
      _raiseSheet();
    },
    tileProvider: widget.tileProvider,
  );

  Widget _filterArea(BuildContext context, _SheetLayout layout) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(
      height: layout.filters,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Solid once the list is up, when no map is left to see.
          ListenableBuilder(
            listenable: _sheet,
            builder: (context, _) => IgnorePointer(
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor.withValues(
                  alpha: _mapUnavailable ? 1 : layout.raised(_sheetSize),
                ),
              ),
            ),
          ),
          Column(
            children: [
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: ContentWidth(child: _kinds()),
              ),
              const SizedBox(height: AppSpacing.xs),
              StationFilterBar(
                finder: _finder,
                onChoosePlace: _choosePlace,
                onChooseCompanies: _chooseCompanies,
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _listSheet(_SheetLayout layout) => DraggableScrollableSheet(
    key: const Key('station.sheet'),
    controller: _sheet,
    minChildSize: layout.collapsed,
    initialChildSize: layout.initial,
    maxChildSize: layout.full,
    snap: true,
    snapSizes: [layout.half],
    snapAnimationDuration: AppMotion.isReduced(context)
        ? const Duration(milliseconds: 1)
        : AppMotion.standard,
    builder: (context, controller) {
      _list = controller;
      final scheme = Theme.of(context).colorScheme;
      return Material(
        color: scheme.surface,
        elevation: 6,
        shadowColor: stationShadow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Column(
          children: [
            _SheetHeader(
              height: layout.header,
              finder: _finder,
              sheet: _sheet,
              size: () => _sheetSize,
              layout: layout,
              nearest: _nearest(context),
              onMove: _moveSheet,
            ),
            Expanded(child: _stationList(controller)),
          ],
        ),
      );
    },
  );

  Widget _stationList(ScrollController controller) {
    final selected = _finder.selected;
    final results = selected != null && _finder.selectedOnMap
        ? [
            _finder.results.firstWhere((r) => r.station == selected),
            for (final result in _finder.results)
              if (result.station != selected) result,
          ]
        : _finder.results;
    return CustomScrollView(
      key: const Key('station.results'),
      controller: controller,
      slivers: [
        if (_mapUnavailable)
          SliverToBoxAdapter(child: _Inset(child: _noMap(context))),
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
                child: StationCard(
                  station: station,
                  metres: metres,
                  town: _finder.town,
                  links: widget.services.links,
                  selected: station == selected,
                  onSelected: (card) => _selectInList(station, card),
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: _Inset(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: StationSourcesText(directory: _finder.directory!),
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }

  Widget _noMap(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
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

/// Heights of the filters and of the sheet's three positions; the positions
/// are parts of [height].
class _SheetLayout {
  const _SheetLayout._({
    required this.height,
    required this.filters,
    required this.header,
    required this.collapsed,
    required this.half,
    required this.full,
    required this.initial,
  });

  factory _SheetLayout.of(
    BuildContext context,
    Size size, {
    required String? nearest,
    required bool startOpen,
  }) {
    final height = size.height;
    final scaler = MediaQuery.textScalerOf(context);
    final filters =
        AppSpacing.xs * 3 +
        StationKindSelector.heightOf(context) +
        StationFilterBar.heightOf(context);
    // The town's name may need a second line.
    final text = TextPainter(
      text: TextSpan(
        text: nearest,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: _SheetHeader.nearestLines,
    )..layout(maxWidth: math.max(0, size.width - _SheetHeader.besideText));
    final header =
        AppSpacing.lg +
        math.max(
          AppSizes.minTouchTarget,
          scaledText(context, 26) +
              math.max(scaledText(context, 20), text.height + 2),
        );
    text.dispose();
    final bottom = MediaQuery.paddingOf(context).bottom;
    final collapsed = ((header + bottom + 1) / height).clamp(0.0, 0.6);
    // Leaves the filters free.
    final full = ((height - filters) / height).clamp(collapsed, 1.0);
    final half = math.min(math.max(0.5, collapsed), full);
    return _SheetLayout._(
      height: height,
      filters: filters,
      header: header,
      collapsed: collapsed,
      half: half,
      full: full,
      initial: startOpen ? half : collapsed,
    );
  }

  final double height;
  final double filters;
  final double header;
  final double collapsed;
  final double half;
  final double full;
  final double initial;

  /// From 0 when half open to 1 when fully open.
  double raised(double size) =>
      full <= half ? 0 : ((size - half) / (full - half)).clamp(0.0, 1.0);
}

class _Inset extends StatelessWidget {
  const _Inset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    child: ContentWidth(child: child),
  );
}

/// In place of the map, without internet; the list says why.
class _NoMap extends StatelessWidget {
  const _NoMap();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Align(
        alignment: const Alignment(0, -0.4),
        child: Icon(
          Icons.map_outlined,
          size: 48,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The map's credit and buttons, right above the sheet. The buttons leave
/// when the sheet covers the map.
class _OnMap extends StatelessWidget {
  const _OnMap({
    required this.sheet,
    required this.size,
    required this.layout,
    required this.town,
    required this.onRecenter,
    required this.onSources,
  });

  final DraggableScrollableController sheet;
  final double Function() size;
  final _SheetLayout layout;

  /// What the map is centred on; `null` is the user.
  final String? town;
  final VoidCallback onRecenter;
  final VoidCallback onSources;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final town = this.town;
    final credit = scaledText(context, 20) + AppSpacing.md;
    const between = SizedBox.square(dimension: AppSpacing.sm);
    final buttons = [
      _MapButton(
        buttonKey: const Key('station.sources'),
        icon: Icons.info_outline,
        tooltip: l10n.stationSourcesTitle,
        onPressed: onSources,
      ),
      between,
      _MapButton(
        buttonKey: const Key('station.recenter'),
        icon: town == null ? Icons.my_location : Icons.location_city_outlined,
        tooltip: town == null
            ? l10n.stationRecenter
            : l10n.stationRecenterTown(isolated(town)),
        onPressed: onRecenter,
      ),
    ];
    // In a row where the map is too low for a column.
    final isLow =
        layout.height * (1 - layout.half) - layout.filters - credit <
        2 * AppSizes.minTouchTarget + AppSpacing.lg;
    return ListenableBuilder(
      listenable: sheet,
      builder: (context, child) {
        final opacity = 1 - (layout.raised(size()) * 4).clamp(0.0, 1.0);
        return Padding(
          padding: EdgeInsets.only(bottom: layout.height * size()),
          child: Stack(
            children: [
              const OsmCredit(textKey: Key('station.mapCredit')),
              if (opacity > 0)
                PositionedDirectional(
                  end: AppSpacing.md,
                  bottom: credit,
                  child: Opacity(opacity: opacity, child: child),
                ),
            ],
          ),
        );
      },
      child: isLow
          ? Row(mainAxisSize: MainAxisSize.min, children: buttons)
          : Column(mainAxisSize: MainAxisSize.min, children: buttons),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.buttonKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final Key buttonKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: buttonKey,
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.primary,
        elevation: stationFloatingElevation,
        shadowColor: stationShadow,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
      ),
      onPressed: () {
        AppHaptics.press();
        onPressed();
      },
    );
  }
}

/// The top of the sheet: how many stations there are and the nearest one's
/// distance. It is dragged, or moved with its button, which also serves
/// screen readers.
class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.height,
    required this.finder,
    required this.sheet,
    required this.size,
    required this.layout,
    required this.nearest,
    required this.onMove,
  });

  final double height;
  final StationFinderController finder;
  final DraggableScrollableController sheet;
  final double Function() size;
  final _SheetLayout layout;
  final String? nearest;
  final ValueChanged<double> onMove;

  static const int nearestLines = 2;

  /// The width that the text leaves for the button and the edges.
  static const double besideText =
      AppSpacing.xl + AppSpacing.md + AppSizes.minTouchTarget;

  static const double _fling = 500;

  void _onDrag(DragUpdateDetails details) => sheet.jumpTo(
    (sheet.size - details.primaryDelta! / layout.height).clamp(
      layout.collapsed,
      layout.full,
    ),
  );

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final stops = [layout.collapsed, layout.half, layout.full];
    final now = sheet.size;
    onMove(
      velocity < -_fling
          ? stops.firstWhere((s) => s > now, orElse: () => layout.full)
          : velocity > _fling
          ? stops.lastWhere((s) => s < now, orElse: () => layout.collapsed)
          : stops.reduce((a, b) => (a - now).abs() <= (b - now).abs() ? a : b),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GestureDetector(
      key: const Key('station.sheetHeader'),
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragUpdate: _onDrag,
      onVerticalDragEnd: _onDragEnd,
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: 32,
              height: 4,
              decoration: ShapeDecoration(
                color: scheme.outline.withValues(alpha: 0.6),
                shape: const StadiumBorder(),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.xl,
                  end: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.stationCount(
                              finder.results.length,
                              finder.kinds,
                            ),
                            key: const Key('station.count'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              height: 1.4,
                            ),
                          ),
                          if (nearest case final nearest?)
                            Text(
                              nearest,
                              maxLines: nearestLines,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    ListenableBuilder(
                      listenable: sheet,
                      builder: (context, _) {
                        final isFull = size() > layout.full - 0.02;
                        return IconButton(
                          key: const Key('station.sheetButton'),
                          tooltip: isFull
                              ? l10n.stationListCollapse
                              : l10n.stationListExpand,
                          icon: AnimatedRotation(
                            turns: isFull ? 0.5 : 0,
                            duration: AppMotion.of(context, AppMotion.standard),
                            curve: AppMotion.enter,
                            child: const Icon(Icons.expand_less),
                          ),
                          onPressed: () => onMove(
                            isFull
                                ? layout.collapsed
                                : size() < layout.half - 0.02
                                ? layout.half
                                : layout.full,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

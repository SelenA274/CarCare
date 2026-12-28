import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/brand/car_care_logo.dart';
import '../application/garage_controller.dart';
import '../application/garage_services.dart';
import '../application/vehicle_actions_controller.dart';
import '../domain/vehicle.dart';
import 'vehicle_details_screen.dart';
import 'vehicle_form_screen.dart';
import 'vehicle_messages.dart';
import 'widgets/garage_status_views.dart';
import 'widgets/vehicle_action_flows.dart';
import 'widgets/vehicle_menu_button.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../../app/motion.dart';
import '../../../shared/widgets/record_widgets.dart';

/// SCR-03 – Vehicle list with Active and Archive tabs, an add button and a
/// menu per vehicle (GAR-FR-03). There is no limit on the number of
/// vehicles (GAR-FR-01).
class VehicleListScreen extends StatefulWidget {
  const VehicleListScreen({
    super.key,
    required this.garage,
    required this.services,
  });

  final GarageController garage;
  final GarageServices services;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
  }) => MaterialPageRoute<void>(
    builder: (_) => VehicleListScreen(garage: garage, services: services),
  );

  @override
  State<VehicleListScreen> createState() => _VehicleListScreenState();
}

class _VehicleListScreenState extends State<VehicleListScreen> {
  late final VehicleActionsController _actions = VehicleActionsController(
    repository: widget.services.repository,
    ownerId: widget.garage.ownerId,
  );

  @override
  void dispose() {
    _actions.dispose();
    super.dispose();
  }

  Future<void> _openForm({Vehicle? vehicle}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final savedId = await Navigator.of(context).push(
      VehicleFormScreen.route(
        services: widget.services,
        ownerId: widget.garage.ownerId,
        vehicle: vehicle,
      ),
    );
    if (savedId == null) return;
    showResultSnackBar(
      messenger,
      key: const Key('vehicle.saved'),
      message: l10n.vehicleSaved,
    );
  }

  void _openDetails(Vehicle vehicle) => Navigator.of(context).push(
    VehicleDetailsScreen.route(
      garage: widget.garage,
      services: widget.services,
      vehicleId: vehicle.id,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Semantics(header: true, child: Text(l10n.dashboardMyVehicles)),
          bottom: TabBar(
            tabs: [
              Tab(
                key: const Key('garage.tabActive'),
                text: l10n.garageTabActive,
              ),
              Tab(
                key: const Key('garage.tabArchived'),
                text: l10n.garageTabArchived,
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          key: const Key('garage.add'),
          tooltip: l10n.dashboardAddVehicle,
          onPressed: () => _openForm(),
          child: const Icon(Icons.add),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.garage, _actions]),
            builder: (context, _) {
              final garage = widget.garage;
              final failure = garage.failure;
              final Widget content;
              if (garage.isLoading) {
                content = const SingleChildScrollView(
                  padding: EdgeInsets.all(AppSpacing.page),
                  child: ContentWidth(child: GarageLoadingView()),
                );
              } else if (failure != null) {
                content = SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  child: GarageErrorView(
                    failure: failure,
                    onRetry: garage.retry,
                  ),
                );
              } else {
                content = TabBarView(
                  children: [
                    _VehicleTab(
                      key: const Key('garage.activeList'),
                      vehicles: garage.activeVehicles,
                      emptyTitle: l10n.dashboardNoActiveTitle,
                      emptyBody: l10n.garageEmptyActiveBody,
                      itemBuilder: _tile,
                    ),
                    _VehicleTab(
                      key: const Key('garage.archivedList'),
                      vehicles: garage.archivedVehicles,
                      emptyTitle: l10n.garageEmptyArchivedTitle,
                      emptyBody: l10n.garageEmptyArchivedBody,
                      itemBuilder: _tile,
                    ),
                  ],
                );
              }
              return ContentFade(
                phase: garage.isLoading
                    ? ContentPhase.loading
                    : failure != null
                    ? ContentPhase.error
                    : ContentPhase.content,
                child: content,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, Vehicle vehicle) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: Key('garage.vehicle.${vehicle.id}'),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minVerticalPadding: AppSpacing.md,
        contentPadding: const EdgeInsetsDirectional.only(
          start: AppSpacing.lg,
          end: AppSpacing.xs,
        ),
        leading: ExcludeSemantics(
          child: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            child: CarSymbol(height: 14, bodyColor: scheme.onPrimaryContainer),
          ),
        ),
        title: Text(vehicle.displayName),
        subtitle: Text(
          vehicle.isArchived
              ? '${l10n.vehicleSubtitle(vehicle)} · ${l10n.vehicleArchivedBadge}'
              : l10n.vehicleSubtitle(vehicle),
        ),
        onTap: () => _openDetails(vehicle),
        trailing: VehicleMenuButton(
          vehicle: vehicle,
          enabled: !_actions.isBusy,
          onEdit: () => _openForm(vehicle: vehicle),
          onArchive: () => confirmAndArchive(context, _actions, vehicle),
          onDelete: () => confirmAndDelete(context, _actions, vehicle),
        ),
      ),
    );
  }
}

class _VehicleTab extends StatelessWidget {
  const _VehicleTab({
    super.key,
    required this.vehicles,
    required this.emptyTitle,
    required this.emptyBody,
    required this.itemBuilder,
  });

  final List<Vehicle> vehicles;
  final String emptyTitle;
  final String emptyBody;
  final Widget Function(BuildContext, Vehicle) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (vehicles.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const SizedBox(height: AppSpacing.xxl),
          Semantics(
            header: true,
            child: Text(
              emptyTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            emptyBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      // Room for the add button below the last vehicle.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        96,
      ),
      itemCount: vehicles.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: itemBuilder(context, vehicles[i]),
        ),
      ),
    );
  }
}

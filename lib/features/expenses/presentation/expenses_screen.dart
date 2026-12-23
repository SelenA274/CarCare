import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../fuel/presentation/fuel_log_screen.dart';
import '../../maintenance/presentation/maintenance_details_screen.dart';
import '../../maintenance/presentation/maintenance_messages.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/vehicle_records_controller.dart';
import '../domain/cost_ledger.dart';
import '../domain/expense.dart';
import 'expense_form_screen.dart';
import 'expense_messages.dart';
import '../../../app/motion.dart';
import '../../../shared/widgets/animated_amount.dart';

/// SCR-07 – Expenses (EXP-FR-01 … 08): vehicle filter, monthly summary in
/// the seven categories (with refuels, charging and maintenance costs included
/// automatically), and the list of costs in a date range, with add (+).
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    super.key,
    required this.garage,
    required this.services,
    this.initialVehicleId,
    this.now,
  });

  final GarageController garage;
  final GarageServices services;
  final String? initialVehicleId;

  /// Today, injectable for tests.
  final DateTime? now;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
    String? initialVehicleId,
  }) => MaterialPageRoute<void>(
    builder: (_) => ExpensesScreen(
      garage: garage,
      services: services,
      initialVehicleId: initialVehicleId,
    ),
  );

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late final DateTime _today = CalendarDate.today(widget.now);
  late int _year = _today.year;
  late int _month = _today.month;

  /// A custom range for the list; `null` shows the selected month.
  CalendarRange? _range;

  String? _vehicleId;
  VehicleRecordsController? _records;

  List<Vehicle> get _vehicles => [
    ...widget.garage.activeVehicles,
    ...widget.garage.archivedVehicles,
  ];

  @override
  void initState() {
    super.initState();
    widget.garage.addListener(_onGarage);
    _selectVehicle(
      widget.initialVehicleId ?? widget.garage.selectedVehicle?.id,
    );
  }

  @override
  void dispose() {
    widget.garage.removeListener(_onGarage);
    _records?.dispose();
    super.dispose();
  }

  /// Keeps a valid vehicle selected when vehicles change (e.g. deleted).
  void _onGarage() {
    if (_vehicleId == null || widget.garage.vehicleById(_vehicleId!) == null) {
      setState(() => _selectVehicle(null));
    }
  }

  void _selectVehicle(String? id) {
    final vehicles = _vehicles;
    String? chosen;
    if (id != null && vehicles.any((v) => v.id == id)) {
      chosen = id;
    } else if (vehicles.isNotEmpty) {
      chosen = vehicles.first.id;
    }
    if (chosen == _vehicleId && _records != null) return;
    _records?.dispose();
    _vehicleId = chosen;
    _records = chosen == null
        ? null
        : VehicleRecordsController(
            services: widget.services,
            ownerId: widget.garage.ownerId,
            vehicleId: chosen,
          );
  }

  void _shiftMonth(int delta) => setState(() {
    final d = DateTime(_year, _month + delta);
    _year = d.year;
    _month = d.month;
    _range = null;
  });

  Future<void> _pickRange() async {
    final current = _range ?? CalendarRange.month(_year, _month);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1990),
      lastDate: DateTime(_today.year + 5),
      initialDateRange: DateTimeRange(start: current.start, end: current.end),
    );
    if (picked != null) {
      setState(() => _range = CalendarRange(picked.start, picked.end));
    }
  }

  void _openEntry(Vehicle vehicle, CostEntry entry) {
    switch (entry.source) {
      case CostSource.expense:
        if (!vehicle.isActive) return;
        openExpenseForm(
          context,
          garage: widget.garage,
          services: widget.services,
          expense: entry.expense,
        );
      case CostSource.fuel || CostSource.charging:
        Navigator.of(context).push(
          FuelLogScreen.route(
            garage: widget.garage,
            services: widget.services,
            vehicleId: vehicle.id,
            showCharging: entry.source == CostSource.charging,
          ),
        );
      case CostSource.maintenance:
        Navigator.of(context).push(
          MaintenanceDetailsScreen.route(
            garage: widget.garage,
            services: widget.services,
            vehicleId: vehicle.id,
            recordId: entry.recordId,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final records = _records;
    return ListenableBuilder(
      listenable: Listenable.merge([widget.garage, ?records]),
      builder: (context, _) {
        final vehicle = _vehicleId == null
            ? null
            : widget.garage.vehicleById(_vehicleId!);
        final canAdd = widget.garage.activeVehicles.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            title: Semantics(header: true, child: Text(l10n.expensesTitle)),
          ),
          floatingActionButton: canAdd
              ? FloatingActionButton.extended(
                  key: const Key('expenses.add'),
                  onPressed: () => openExpenseForm(
                    context,
                    garage: widget.garage,
                    services: widget.services,
                    vehicleId: vehicle?.isActive == true ? vehicle!.id : null,
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.expenseAdd),
                )
              : null,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.page,
                AppSpacing.page,
                96,
              ),
              children: [
                ContentWidth(
                  child: vehicle == null || records == null
                      ? RecordsEmptyState(
                          key: const Key('expenses.noVehicles'),
                          icon: Icons.directions_car_outlined,
                          title: l10n.expensesTitle,
                          body: l10n.expensesNoVehicles,
                        )
                      : _content(l10n, vehicle, records),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content(
    AppLocalizations l10n,
    Vehicle vehicle,
    VehicleRecordsController records,
  ) {
    final theme = Theme.of(context);
    final vehicles = _vehicles;
    final selector = DropdownButtonFormField<String>(
      key: const Key('expenses.vehicle'),
      initialValue: vehicle.id,
      isExpanded: true,
      decoration: InputDecoration(labelText: l10n.expenseVehicleLabel),
      onChanged: (id) => setState(() => _selectVehicle(id)),
      items: [
        for (final v in vehicles)
          DropdownMenuItem(
            value: v.id,
            child: Text(
              v.isArchived
                  ? l10n.expensesArchivedVehicle(v.displayName)
                  : v.displayName,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
    final head = <Widget>[
      KeyedSubtree(key: ValueKey(vehicle.id), child: selector),
      const SizedBox(height: AppSpacing.lg),
    ];
    Widget page(ContentPhase phase, Widget body) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...head,
        ContentFade(phase: phase, child: body),
      ],
    );
    if (records.isLoading) {
      return page(ContentPhase.loading, const RecordsLoadingView());
    }
    if (records.failure != null) {
      return page(
        ContentPhase.error,
        RecordsErrorView(failure: records.failure!, onRetry: records.retry),
      );
    }
    final ledger = records.ledger;
    final summary = ledger.month(_year, _month);
    final range = _range ?? CalendarRange.month(_year, _month);
    final entries = ledger.inRange(range);
    final rangeTotal = entries.fold<int>(0, (s, e) => s + e.amountAgorot);
    return page(
      ContentPhase.content,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('expenses.previousMonth'),
                tooltip: l10n.expensesPreviousMonth,
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  l10n.formatMonth(_year, _month),
                  key: const Key('expenses.month'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                key: const Key('expenses.nextMonth'),
                tooltip: l10n.expensesNextMonth,
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          MonthSummaryCard(summary: summary),
          const SizedBox(height: AppSpacing.lg),
          SectionCard(
            title: l10n.expensesListTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      key: const Key('expenses.range'),
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        l10n.expensesRangeValue(
                          l10n.formatDate(range.start),
                          l10n.formatDate(range.end),
                        ),
                      ),
                      tooltip: l10n.expensesFilterRange,
                      onPressed: _pickRange,
                    ),
                    if (_range != null)
                      TextButton(
                        key: const Key('expenses.rangeReset'),
                        onPressed: () => setState(() => _range = null),
                        child: Text(l10n.expensesFilterReset),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                LabeledValue(
                  key: const Key('expenses.rangeTotal'),
                  label: l10n.expensesRangeTotal,
                  value: l10n.formatMoney(rangeTotal),
                  isLtr: true,
                  valueStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: AppFontWeights.strong,
                  ),
                ),
                const Divider(height: AppSpacing.xl),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Text(
                      l10n.expensesRangeEmpty,
                      key: const Key('expenses.rangeEmpty'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (final e in entries)
                    _EntryTile(entry: e, onTap: () => _openEntry(vehicle, e)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The month's total and all seven categories (EXP-FR-05/06), or "No data"
/// for a month without costs. Used on SCR-07 and the dashboard.
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({
    super.key,
    required this.summary,
    this.title,
    this.compact = false,
  });

  final MonthlySummary summary;
  final String? title;

  /// Only non-zero categories (dashboard).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (summary.isEmpty) {
      return SectionCard(
        key: const Key('expenses.summary'),
        title: title ?? l10n.expensesMonthlySummary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.expensesNoData,
              key: const Key('expenses.noData'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.expensesNoDataBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    final total = summary.totalAgorot;
    return SectionCard(
      key: const Key('expenses.summary'),
      title: title ?? l10n.expensesMonthlySummary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.expensesMonthTotal,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                AnimatedAmount(
                  value: total.toDouble(),
                  format: (value) => ltr(l10n.formatMoney(value.round())),
                  textKey: const Key('expenses.total'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: AppFontWeights.strong,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final c in ExpenseCategory.values)
            if (!compact || summary.byCategory[c]! > 0)
              _CategoryRow(
                category: c,
                amount: summary.byCategory[c]!,
                total: total,
              ),
          if (!compact) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.expensesIncludesNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.amount,
    required this.total,
  });

  final ExpenseCategory category;
  final int amount;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return MergeSemantics(
      key: Key('expenses.category.${category.name}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    expenseCategoryIcon(category),
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: Text(l10n.expenseCategoryName(category)),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  flex: 2,
                  child: Text(
                    ltr(l10n.formatMoney(amount)),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: AppFontWeights.strong,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: AnimatedValue(
                  value: total == 0 ? 0 : amount / total,
                  builder: (context, value) => LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onTap});

  final CostEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = switch (entry.source) {
      CostSource.expense =>
        entry.expense!.details.note ?? l10n.expenseCategoryName(entry.category),
      CostSource.fuel ||
      CostSource.charging => l10n.expenseCategoryName(entry.category),
      CostSource.maintenance => l10n.maintenanceTitle(entry.maintenance!),
    };
    return InkWell(
      key: Key('expenses.entry.${entry.key}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                expenseCategoryIcon(entry.category),
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.formatDate(entry.date),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      RecordTag(label: l10n.costSourceLabel(entry.source)),
                      if (entry.source == CostSource.expense)
                        RecordTag(
                          label: l10n.expenseCategoryName(entry.category),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              flex: 2,
              child: Text(
                ltr(l10n.formatMoney(entry.amountAgorot)),
                textAlign: TextAlign.end,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: AppFontWeights.strong,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

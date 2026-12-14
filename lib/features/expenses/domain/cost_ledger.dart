import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import '../../fuel/domain/fuel_record.dart';
import '../../maintenance/domain/maintenance_record.dart';
import 'expense.dart';

/// Where a cost comes from (EXP §9.2).
enum CostSource {
  /// Entered in the expense form, in the category the user chose.
  expense,

  /// A refuel from the Fuel Log, always in [ExpenseCategory.fuel].
  fuel,

  /// A maintenance record with a cost, always in
  /// [ExpenseCategory.maintenance].
  maintenance,
}

/// One cost of a vehicle, from any source.
@immutable
class CostEntry {
  const CostEntry({
    required this.source,
    required this.recordId,
    required this.category,
    required this.date,
    required this.amountAgorot,
    this.expense,
    this.fuel,
    this.maintenance,
  });

  final CostSource source;

  /// Id of the record in its own collection.
  final String recordId;
  final ExpenseCategory category;
  final DateTime date;
  final int amountAgorot;

  /// The underlying record (exactly one is set, matching [source]).
  final Expense? expense;
  final FuelRecord? fuel;
  final MaintenanceRecord? maintenance;

  /// Unique across sources, so a record is never counted twice.
  String get key => '${source.name}/$recordId';
}

/// All costs of one vehicle, combined from the expense form, the Fuel Log
/// and the Maintenance Log (EXP-FR-07, FUEL-FR-09).
///
/// Each record is stored once, in its own collection, and enters the
/// ledger once: refuels and maintenance costs are never copied into the
/// expenses collection, so nothing is counted twice. Editing or deleting a
/// record changes the ledger the next time it is built.
@immutable
class CostLedger {
  const CostLedger._(this.entries);

  factory CostLedger.of({
    required Iterable<Expense> expenses,
    required Iterable<FuelRecord> fuel,
    required Iterable<MaintenanceRecord> maintenance,
  }) {
    final byKey = <String, CostEntry>{};
    void add(CostEntry e) => byKey[e.key] = e;
    for (final e in expenses) {
      add(
        CostEntry(
          source: CostSource.expense,
          recordId: e.id,
          category: e.details.category,
          date: e.details.date,
          amountAgorot: e.details.amountAgorot,
          expense: e,
        ),
      );
    }
    for (final f in fuel) {
      add(
        CostEntry(
          source: CostSource.fuel,
          recordId: f.id,
          category: ExpenseCategory.fuel,
          date: f.date,
          amountAgorot: f.details.amountAgorot,
          fuel: f,
        ),
      );
    }
    for (final m in maintenance) {
      final cost = m.details.costAgorot;
      // A record without a cost (or with ₪0) is not an expense.
      if (cost == null || cost <= 0) continue;
      add(
        CostEntry(
          source: CostSource.maintenance,
          recordId: m.id,
          category: ExpenseCategory.maintenance,
          date: m.date,
          amountAgorot: cost,
          maintenance: m,
        ),
      );
    }
    final entries = byKey.values.toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.key.compareTo(b.key);
      });
    return CostLedger._(List.unmodifiable(entries));
  }

  /// Every cost, newest first.
  final List<CostEntry> entries;

  /// The costs within [range] (EXP-FR-04).
  List<CostEntry> inRange(CalendarRange range) => [
    for (final e in entries)
      if (range.contains(e.date)) e,
  ];

  MonthlySummary month(int year, int month) => MonthlySummary.of(
    year: year,
    month: month,
    entries: inRange(CalendarRange.month(year, month)),
  );
}

/// The costs of one vehicle in one calendar month, per category
/// (EXP-FR-05/06).
@immutable
class MonthlySummary {
  const MonthlySummary._({
    required this.year,
    required this.month,
    required this.byCategory,
    required this.totalAgorot,
    required this.entryCount,
  });

  factory MonthlySummary.of({
    required int year,
    required int month,
    required Iterable<CostEntry> entries,
  }) {
    final byCategory = {for (final c in ExpenseCategory.values) c: 0};
    var total = 0;
    var count = 0;
    for (final e in entries) {
      if (!CalendarDate.isInMonth(e.date, year, month)) continue;
      byCategory[e.category] = byCategory[e.category]! + e.amountAgorot;
      total += e.amountAgorot;
      count++;
    }
    return MonthlySummary._(
      year: year,
      month: month,
      byCategory: Map.unmodifiable(byCategory),
      totalAgorot: total,
      entryCount: count,
    );
  }

  final int year;
  final int month;

  /// All six categories, in their fixed order, with 0 when empty.
  final Map<ExpenseCategory, int> byCategory;
  final int totalAgorot;
  final int entryCount;

  /// A month without costs is shown as "No data", never as a made-up
  /// value (EXP-FR-06).
  bool get isEmpty => entryCount == 0;
}

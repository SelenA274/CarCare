import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import '../../expenses/domain/cost_ledger.dart';
import '../../expenses/domain/expense.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../vehicles/domain/vehicle.dart';
import 'assistant_electricity.dart';

/// The AI Assistant and History Analysis (AI-FR-01 … 10, SCR-10).
///
/// Answers questions (generally, or for the vehicle and history the user
/// chose) and analyses a vehicle's maintenance and cost history. Throws an
/// `AiException` on failure. Nothing is stored (AI-FR-09, OQ-16).
abstract interface class CarAssistant {
  /// Answers [question]. [history] holds the earlier questions and answers
  /// of this conversation (in memory only). [vehicle] is the optional
  /// context the user chose.
  Future<AssistantAnswer> ask({
    required String question,
    required List<AssistantExchange> history,
    required AssistantVehicleData? vehicle,
    required String languageCode,
  });

  /// Analyses [vehicle]'s maintenance and cost records (AI-FR-06/07).
  Future<HistoryAnalysis> analyze({
    required AssistantVehicleData vehicle,
    required String languageCode,
  });
}

/// An earlier question and its answer, sent back as conversation context.
@immutable
class AssistantExchange {
  const AssistantExchange({required this.question, required this.answer});
  final String question;
  final String answer;
}

/// The only vehicle data sent to the AI service (AI-FR-09, NFR-05): make,
/// model, year, odometer, vehicle type and powertrain, and the records'
/// dates, types, odometer readings, costs and descriptions. A question about
/// a vehicle that charges also gets its electricity totals
/// ([AssistantElectricity]). Never the battery capacity, home tariff, single
/// charges' time, location or battery level, licence plate, record ids,
/// expense notes, photos or account details.
@immutable
class AssistantVehicleData {
  const AssistantVehicleData({
    required this.vehicle,
    required this.maintenance,
    required this.costs,
    required this.totals,
    this.electricity,
  });

  /// [maintenance] and the [ledger]'s costs of [vehicle], newest first and
  /// limited to [maxMaintenance] and [maxCosts] records, of which at most
  /// [maxEnergyCosts] are refuels and charges: a vehicle charged every day
  /// would otherwise push out its insurance or tires. [totals] are computed
  /// by the app from every cost in the [ledger], so the AI never adds
  /// amounts up itself.
  factory AssistantVehicleData.of(
    Vehicle vehicle, {
    required List<MaintenanceRecord> maintenance,
    required CostLedger ledger,
    AssistantElectricity? electricity,
  }) => AssistantVehicleData(
    vehicle: vehicle,
    maintenance: ([...maintenance]..sort(MaintenanceRecord.newestFirst))
        .take(maxMaintenance)
        .map((r) => r.details)
        .toList(),
    costs: _listedCosts(ledger.entries),
    totals: AssistantCostTotals.of(ledger.entries),
    electricity: electricity,
  );

  static List<CostEntry> _listedCosts(List<CostEntry> newestFirst) {
    final listed = <CostEntry>[];
    var energy = 0;
    for (final e in newestFirst) {
      if (listed.length == maxCosts) break;
      switch (e.source) {
        // Part of the maintenance records already.
        case CostSource.maintenance:
          continue;
        case CostSource.fuel || CostSource.charging:
          if (energy == maxEnergyCosts) continue;
          energy++;
        case CostSource.expense:
          break;
      }
      listed.add(e);
    }
    return listed;
  }

  static const int maxMaintenance = 60;
  static const int maxCosts = 120;
  static const int maxEnergyCosts = 60;
  static const int maxDescription = 200;

  final Vehicle vehicle;
  final List<MaintenanceDetails> maintenance;
  final List<CostEntry> costs;
  final AssistantCostTotals totals;

  /// `null` without charges, or for a vehicle that does not charge.
  final AssistantElectricity? electricity;

  int get recordCount => maintenance.length + costs.length;
  bool get hasMaintenance => maintenance.isNotEmpty;

  /// The earliest and latest record dates, or `null` without records.
  (DateTime, DateTime)? get period {
    final dates = [
      for (final m in maintenance) m.date,
      for (final c in costs) c.date,
    ];
    if (dates.isEmpty) return null;
    dates.sort();
    return (dates.first, dates.last);
  }

  /// The data as compact JSON for the request. [withElectricity] adds the
  /// electricity totals: for questions only. The history analysis works on
  /// maintenance and expense records (master PRD, AI component), where
  /// charging appears as a cost.
  String toJson({required DateTime today, bool withElectricity = false}) {
    final d = vehicle.details;
    return jsonEncode({
      'today': CalendarDate.format(today),
      'vehicle': {
        'make': d.make,
        'model': d.model,
        'year': d.year,
        'odometerKm': ?d.odometerKm,
        'vehicleType': d.vehicleType.name,
        'powertrain': ?d.powertrain?.name,
      },
      'maintenance': [
        for (final m in maintenance)
          {
            'date': CalendarDate.format(m.date),
            'type': m.type.name,
            'odometerKm': ?m.odometerKm,
            if (m.costAgorot != null) 'costILS': m.costAgorot! / 100,
            if (m.description != null)
              'description': clip(m.description!, maxDescription),
          },
      ],
      'otherCosts': [
        for (final c in costs)
          {
            'date': CalendarDate.format(c.date),
            'category': c.category.name,
            'amountILS': c.amountAgorot / 100,
          },
      ],
      'totals': totals.toJson(),
      if (withElectricity) 'electricity': ?electricity?.toJson(),
    });
  }
}

/// Cost totals of a vehicle, computed by the app in whole agorot from every
/// cost in its ledger (expenses, refuels, charges and maintenance costs), so
/// answers
/// about sums never depend on the AI's arithmetic.
@immutable
class AssistantCostTotals {
  const AssistantCostTotals._(this._all, this._byYear, this._byMonth);

  factory AssistantCostTotals.of(Iterable<CostEntry> entries) {
    final all = _Sum();
    final byYear = <int, _Sum>{};
    final byMonth = <String, _Sum>{};
    for (final e in entries) {
      all.add(e);
      byYear.putIfAbsent(e.date.year, _Sum.new).add(e);
      byMonth.putIfAbsent(_monthKey(e.date), _Sum.new).add(e);
    }
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
    // 'YYYY-MM' keys sort by date as text.
    final months = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
    return AssistantCostTotals._(
      all,
      {for (final y in years) y: byYear[y]!},
      {for (final m in months.take(maxMonths)) m: byMonth[m]!},
    );
  }

  /// Months listed, the most recent ones (per-year totals cover the rest).
  static const int maxMonths = 24;

  final _Sum _all;
  final Map<int, _Sum> _byYear;
  final Map<String, _Sum> _byMonth;

  static String _monthKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  Map<String, Object> toJson() => {
    'note':
        'Computed by the app from every cost of this vehicle (maintenance '
        'costs, refuels, charging and other expenses), including records not '
        'listed '
        'above. Use these values for any sum; never add amounts yourself.',
    'allTime': _all.toJson(),
    'byYear': [
      for (final MapEntry(:key, :value) in _byYear.entries)
        {'year': key, ...value.toJson()},
    ],
    'byMonth': [
      for (final MapEntry(:key, :value) in _byMonth.entries)
        {'month': key, ...value.toJson()},
    ],
  };
}

/// A running sum of costs, overall and per category, in agorot.
class _Sum {
  int totalAgorot = 0;
  int count = 0;
  final Map<ExpenseCategory, int> byCategory = {};

  void add(CostEntry e) {
    totalAgorot += e.amountAgorot;
    count++;
    byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amountAgorot;
  }

  Map<String, Object> toJson() => {
    'totalILS': totalAgorot / 100,
    'costCount': count,
    'byCategoryILS': {
      for (final c in ExpenseCategory.values)
        if (byCategory[c] != null) c.name: byCategory[c]! / 100,
    },
  };
}

/// [text] cut to [max] characters with "…", never inside a surrogate pair.
String clip(String text, int max) {
  final t = text.trim();
  if (t.length <= max) return t;
  var end = max - 1;
  final unit = t.codeUnitAt(end - 1);
  if (unit >= 0xD800 && unit <= 0xDBFF) end--;
  return '${t.substring(0, end)}…';
}

/// An answer of the assistant (AI-FR-03/05).
@immutable
class AssistantAnswer {
  const AssistantAnswer({required this.text, this.safetyConcern = false});

  final String text;

  /// The question concerns a possible safety or mechanical fault: the
  /// screen adds that this is not a professional diagnosis and the vehicle
  /// should be checked (AI-FR-05, US-07 AC-4).
  final bool safetyConcern;
}

/// A history analysis (AI-FR-06/07): repeats, unusual costs, observations
/// and suggestions, and any limits of the data. Empty lists mean nothing
/// was found.
@immutable
class HistoryAnalysis {
  const HistoryAnalysis({
    this.repeats = const [],
    this.unusualCosts = const [],
    this.observations = const [],
    this.suggestions = const [],
    this.limitations,
  });

  final List<String> repeats;
  final List<String> unusualCosts;
  final List<String> observations;
  final List<String> suggestions;
  final String? limitations;

  bool get isEmpty =>
      repeats.isEmpty &&
      unusualCosts.isEmpty &&
      observations.isEmpty &&
      suggestions.isEmpty;
}

/// Fewer records than this: the analysis is shown as limited (AI-FR-07).
const int minRecordsForAnalysis = 3;

/// Reads the AI service's JSON answers. Anything unexpected is rejected
/// with a [FormatException] (shown as "the answer couldn't be used").
abstract final class AssistantParser {
  static const answerKey = 'answer';
  static const safetyKey = 'safetyConcern';
  static const repeatsKey = 'repeats';
  static const unusualCostsKey = 'unusualCosts';
  static const observationsKey = 'observations';
  static const suggestionsKey = 'suggestions';
  static const limitationsKey = 'limitations';

  static const int maxAnswer = 4000;
  static const int maxItem = 400;
  static const int maxItems = 8;

  static AssistantAnswer answer(String text) {
    final json = _object(text);
    final answer = _text(json[answerKey], maxAnswer);
    if (answer == null) throw const FormatException('no answer');
    final safety = json[safetyKey];
    return AssistantAnswer(text: answer, safetyConcern: safety == true);
  }

  static HistoryAnalysis analysis(String text) {
    final json = _object(text);
    return HistoryAnalysis(
      repeats: _list(json[repeatsKey]),
      unusualCosts: _list(json[unusualCostsKey]),
      observations: _list(json[observationsKey]),
      suggestions: _list(json[suggestionsKey]),
      limitations: _text(json[limitationsKey], maxItem),
    );
  }

  static Map<String, dynamic> _object(String text) {
    var t = text.trim();
    if (t.startsWith('```')) {
      t = t.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      t = t.replaceFirst(RegExp(r'\s*```$'), '');
    }
    final Object? decoded = jsonDecode(t);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('not an object');
    }
    return decoded;
  }

  static String? _text(Object? value, int max) {
    if (value is! String) return null;
    final t = value.trim();
    return t.isEmpty ? null : clip(t, max);
  }

  static List<String> _list(Object? value) {
    if (value is! List) return const [];
    return [for (final item in value) ?_text(item, maxItem)]
        .take(maxItems)
        .toList();
  }
}

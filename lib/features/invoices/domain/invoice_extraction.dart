import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../maintenance/domain/maintenance_validators.dart';

/// The four fields read from an invoice (INV-FR-01, INV-FR-03).
enum InvoiceField { date, type, description, cost }

/// What the AI read from an invoice. A field is `null` when it was
/// missing, unreadable or invalid; such fields are marked for manual entry
/// on the review screen (INV-FR-04). Nothing here is saved before the user
/// confirms (INV-FR-05).
@immutable
class InvoiceExtraction {
  const InvoiceExtraction({
    this.date,
    this.type,
    this.description,
    this.costAgorot,
  });

  /// Nothing could be read.
  static const InvoiceExtraction empty = InvoiceExtraction();

  final DateTime? date;
  final MaintenanceEventType? type;
  final String? description;

  /// Total cost in agorot (₪ × 100).
  final int? costAgorot;

  /// Fields that must be checked and entered by hand.
  Set<InvoiceField> get missingFields => {
    if (date == null) InvoiceField.date,
    if (type == null) InvoiceField.type,
    if (description == null) InvoiceField.description,
    if (costAgorot == null) InvoiceField.cost,
  };

  @override
  bool operator ==(Object other) =>
      other is InvoiceExtraction &&
      other.date == date &&
      other.type == type &&
      other.description == description &&
      other.costAgorot == costAgorot;

  @override
  int get hashCode => Object.hash(date, type, description, costAgorot);
}

/// Turns the AI's JSON answer into an [InvoiceExtraction]. Pure, unit-tested.
///
/// The answer is untrusted: every value is checked with the same rules as
/// the maintenance form, and anything invalid becomes "missing" instead of
/// being shown as a fact (G7, NFR-13).
abstract final class InvoiceExtractionParser {
  /// JSON keys of the answer (see `InvoiceExtractor.responseSchema`).
  static const String dateKey = 'date';
  static const String typeKey = 'type';
  static const String descriptionKey = 'description';
  static const String totalKey = 'totalCost';
  static const String currencyKey = 'currency';

  /// Throws a [FormatException] when [text] is not a JSON object.
  static InvoiceExtraction parse(String text, {DateTime? now}) {
    final decoded = jsonDecode(_stripCodeFence(text.trim()));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Not a JSON object');
    }
    return InvoiceExtraction(
      date: _date(decoded[dateKey], now),
      type: _type(decoded[typeKey]),
      description: _description(decoded[descriptionKey]),
      costAgorot: _cost(decoded[totalKey], decoded[currencyKey]),
    );
  }

  /// Some models wrap JSON in a Markdown code block.
  static String _stripCodeFence(String text) {
    if (!text.startsWith('```')) return text;
    final firstLineEnd = text.indexOf('\n');
    final end = text.lastIndexOf('```');
    if (firstLineEnd < 0 || end <= firstLineEnd) return text;
    return text.substring(firstLineEnd + 1, end).trim();
  }

  static DateTime? _date(Object? value, DateTime? now) {
    final date = CalendarDate.parse(value);
    if (date == null) return null;
    return MaintenanceValidators.date(date, now: now) == null ? date : null;
  }

  static MaintenanceEventType? _type(Object? value) {
    for (final type in MaintenanceEventType.values) {
      if (type.name == value) return type;
    }
    return null;
  }

  static String? _description(Object? value) {
    if (value is! String) return null;
    // One line per item at most, without repeated spaces.
    var text = value
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
    if (text.isEmpty) return null;
    const max = MaintenanceValidators.descriptionMaxLength;
    if (text.length > max) {
      var cut = text.substring(0, max - 1);
      // Never leave half of a surrogate pair (emoji) at the end.
      final last = cut.codeUnitAt(cut.length - 1);
      if (last >= 0xD800 && last <= 0xDBFF) {
        cut = cut.substring(0, cut.length - 1);
      }
      text = '$cut…';
    }
    return text;
  }

  /// Amounts in another currency are not converted: the user enters the
  /// amount in ₪ (master PRD: costs are in ILS).
  static int? _cost(Object? value, Object? currency) {
    if (value is! num || !value.isFinite) return null;
    if (currency is String &&
        currency.trim().isNotEmpty &&
        currency.trim().toUpperCase() != 'ILS') {
      return null;
    }
    final agorot = (value * 100).round();
    if (agorot < 0 || agorot > Money.maxAgorot) return null;
    return agorot;
  }
}

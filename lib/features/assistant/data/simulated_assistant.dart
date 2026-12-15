import 'dart:convert';

import 'package:flutter/widgets.dart' show TextDirection;

import '../../../shared/ai/ai_service.dart';
import '../../../shared/formatting/text_direction.dart';
import '../domain/assistant.dart';

// Simulated answers of the assistant for local runs and tests: no AI service
// is called and nothing leaves the device. The answers are built from the
// request itself, so the screens can be checked with real records.

const _safetyWords = [
  'brake',
  'steer',
  'tyre',
  'tire',
  'smoke',
  'leak',
  'warning',
  'noise',
  'overheat',
  'vibrat',
  'בלם',
  'בלמ',
  'הגה',
  'צמיג',
  'עשן',
  'דליפ',
  'נורה',
  'נורת',
  'רעש',
  'התחממ',
  'רעיד',
];

/// The analysis is written in the app's language.
bool _isHebrew(AiRequest request) =>
    request.systemInstruction?.contains('Write every text in Hebrew.') ?? false;

/// Like the real assistant, an answer follows the language of the question
/// ([question]); the app's language only when it has no letters.
bool _answersInHebrew(AiRequest request, String question) =>
    switch (textDirectionOf(question, fallback: TextDirection.ltr)) {
      _ when !RegExp(r'[A-Za-z\u0590-\u05FF]').hasMatch(question) =>
        request.systemInstruction?.contains('numbers), write in Hebrew') ??
            false,
      TextDirection.rtl => true,
      TextDirection.ltr => false,
    };

String _lastUserText(AiRequest request) {
  final turn = request.turns.lastWhere((t) => t.role == AiRole.user);
  return turn.parts.whereType<AiTextPart>().map((p) => p.text).join('\n');
}

Map<String, dynamic>? _data(String text, String marker, [String? end]) {
  final start = text.indexOf(marker);
  if (start < 0) return null;
  var json = text.substring(start + marker.length);
  if (end != null && json.contains(end)) json = json.split(end).first;
  return jsonDecode(json.trim()) as Map<String, dynamic>;
}

/// A simulated answer to a question ([AiPurpose.assistant]).
Future<String> simulatedAssistantResponse(AiRequest request) async {
  final text = _lastUserText(request);
  // The question, without the language line the app adds after a question
  // without words.
  final question = text
      .split('Question:')
      .last
      .split('\n\nThe question has no words')
      .first
      .toLowerCase();
  final he = _answersInHebrew(request, question);
  final data = _data(text, 'Vehicle data (JSON):', '\n\nQuestion:');
  final safety = _safetyWords.any(question.contains);

  final parts = <String>[
    he
        ? 'תשובה מדומה (לא נעשה שימוש בשירות AI).'
        : 'Simulated answer (no AI service was used).',
  ];
  if (data == null) {
    parts.add(
      he
          ? 'לא נבחר רכב, ולכן זו תשובה כללית.'
          : 'No vehicle was chosen, so this is a general answer.',
    );
  } else {
    final v = data['vehicle'] as Map<String, dynamic>;
    final name = '${v['make']} ${v['model']} ${v['year']}';
    final maintenance = (data['maintenance'] as List)
        .cast<Map<String, dynamic>>();
    if (maintenance.isEmpty) {
      parts.add(
        he
            ? 'אין רשומות טיפול עבור $name, ולכן זו תשובה כללית.'
            : 'There are no maintenance records for the $name, so this is a general answer.',
      );
    } else {
      final last = maintenance.first;
      parts.add(
        he
            ? 'עבור $name יש ${maintenance.length} רשומות טיפול; האחרונה מתאריך ${last['date']} (${last['type']}).'
            : 'For the $name there are ${maintenance.length} maintenance records; the latest is from ${last['date']} (${last['type']}).',
      );
    }
  }
  if (safety) {
    parts.add(
      he
          ? 'ייתכן שמדובר בבעיה בטיחותית או מכנית: מומלץ לבדוק את הרכב אצל מכונאי מוסמך.'
          : 'This may be a safety or mechanical issue: have the vehicle checked by a qualified mechanic.',
    );
  }
  return jsonEncode({
    AssistantParser.answerKey: parts.join(' '),
    AssistantParser.safetyKey: safety,
  });
}

/// A simulated history analysis ([AiPurpose.historyAnalysis]).
Future<String> simulatedAnalysisResponse(AiRequest request) async {
  final he = _isHebrew(request);
  final data = _data(_lastUserText(request), 'Data (JSON):')!;
  final maintenance = (data['maintenance'] as List)
      .cast<Map<String, dynamic>>();
  final costs = (data['otherCosts'] as List).cast<Map<String, dynamic>>();

  final byType = <String, List<String>>{};
  for (final m in maintenance) {
    byType.putIfAbsent(m['type'] as String, () => []).add(m['date'] as String);
  }
  final repeats = [
    for (final e in byType.entries)
      if (e.value.length > 1)
        he
            ? '${e.key}: ${e.value.length} רשומות (${e.value.join(', ')}).'
            : '${e.key}: ${e.value.length} records (${e.value.join(', ')}).',
  ];

  final amounts = <(String, num)>[
    for (final m in maintenance)
      if (m['costILS'] != null)
        ('${m['date']} ${m['type']}', m['costILS'] as num),
    for (final c in costs)
      ('${c['date']} ${c['category']}', c['amountILS'] as num),
  ];
  final unusual = <String>[];
  if (amounts.length >= minRecordsForAnalysis) {
    final sorted = [for (final a in amounts) a.$2]..sort();
    final median = sorted[sorted.length ~/ 2];
    for (final a in amounts) {
      if (median > 0 && a.$2 > median * 2) {
        unusual.add(
          he
              ? '${a.$1}: ‏${a.$2} ₪, יותר מפי שניים מהעלות הטיפוסית ($median ₪).'
              : '${a.$1}: ₪${a.$2}, more than twice the typical cost (₪$median).',
        );
      }
    }
  }
  final count = maintenance.length + costs.length;
  final total = amounts.fold<num>(0, (sum, a) => sum + a.$2);
  return jsonEncode({
    AssistantParser.repeatsKey: repeats,
    AssistantParser.unusualCostsKey: unusual,
    AssistantParser.observationsKey: [
      he
          ? 'תשובה מדומה: נבדקו ${maintenance.length} רשומות טיפול ו-${costs.length} הוצאות נוספות, בסך ${total.toStringAsFixed(0)} ₪.'
          : 'Simulated: ${maintenance.length} maintenance records and ${costs.length} other costs were checked, ₪${total.toStringAsFixed(0)} in total.',
    ],
    AssistantParser.suggestionsKey: [
      if (repeats.isNotEmpty)
        he ? 'כדאי לשקול לבדוק עם המוסך מדוע אותו טיפול חוזר.' : 'You may want to ask your garage why the same work keeps coming back.',
    ],
    AssistantParser.limitationsKey: count < minRecordsForAnalysis
        ? (he
              ? 'יש רק $count רשומות, ולכן לא ניתן להסיק מסקנות.'
              : 'There are only $count records, so no conclusions can be drawn.')
        : null,
  });
}

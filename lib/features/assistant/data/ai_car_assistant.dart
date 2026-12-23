import 'dart:convert';

import '../../../shared/ai/ai_service.dart';
import '../domain/assistant.dart';

/// [CarAssistant] using the shared [AiService] (Gemini through Firebase AI
/// Logic; the Gemini key is never in the app, AI-FR-09). Each request
/// carries only the question, the earlier turns of this conversation and,
/// when the user chose a vehicle, [AssistantVehicleData].
class AiCarAssistant implements CarAssistant {
  AiCarAssistant(this._ai, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AiService _ai;
  final DateTime Function() _clock;

  /// Earlier exchanges sent as context (the conversation is in memory).
  static const int maxHistory = 3;

  static const AiObjectSchema answerSchema = AiObjectSchema({
    AssistantParser.answerKey: AiStringSchema(
      description: 'The answer, in plain text.',
    ),
    AssistantParser.safetyKey: AiBooleanSchema(
      description:
          'true when the question concerns a possible safety or mechanical '
          'fault of the vehicle.',
    ),
  });

  static const AiObjectSchema analysisSchema = AiObjectSchema({
    AssistantParser.repeatsKey: AiArraySchema(
      AiStringSchema(),
      description: 'Repeated work or problems found in the records.',
    ),
    AssistantParser.unusualCostsKey: AiArraySchema(
      AiStringSchema(),
      description: 'Costs that are unusual compared with the other records.',
    ),
    AssistantParser.observationsKey: AiArraySchema(AiStringSchema()),
    AssistantParser.suggestionsKey: AiArraySchema(
      AiStringSchema(),
      description: 'Suggestions phrased as guidance, never as instructions.',
    ),
    AssistantParser.limitationsKey: AiStringSchema(
      nullable: true,
      description: 'What the data does not allow to conclude, or null.',
    ),
  });

  static const String _rules = '''
- You are not a mechanic and this is not a professional diagnosis. Give general guidance only. The app already shows this notice with every answer, so do not add it to your text.
- Write amounts in shekels with the ₪ sign and thousands separators, without a trailing ".0" (for example ₪2,500 or ₪1,416.50), and dates as day, month name and year in the language of the text (for example 5 September 2026, or 5 בספטמבר 2026), never as raw dates such as 2026-09-05.
- Write only in the alphabet of the answer's language (Hebrew letters for Hebrew, Latin letters for English, Arabic letters for Arabic, Cyrillic letters for Russian), plus digits, punctuation, ₪ and names exactly as they appear in the data. Never mix in letters of another alphabet (for example an Arabic, Chinese or Japanese letter inside a Hebrew answer).
- Use only general knowledge and the data provided. Never invent records, costs, dates, prices or facts about the user's vehicle. Say clearly when information is missing or uncertain.
- For any total or sum of costs (per year, per month, per category or overall), quote the values in "totals" exactly as given: the app computed them. Never add, subtract or otherwise calculate amounts yourself. If the figure asked for is not in "totals", say that it is not available instead of calculating it.
- For anything that may concern safety or a mechanical fault (brakes, steering, tyres, warning lights, smoke, leaks, overheating, noises, vibrations), recommend having the vehicle checked by a qualified mechanic, and do not tell the user it is safe to drive.
- Never ask for or repeat personal details (names, phone numbers, addresses, ID or licence plate numbers).''';

  static String assistantInstruction(String languageCode) =>
      '''
You are the CarCare assistant. You answer car questions for a vehicle owner in Israel (currency ILS).
$_rules
- When vehicle data is provided, base the answer on it and mention which records you used. When no maintenance records are provided, say that the answer is general.
- For electricity use or consumption, quote the values in "electricity" exactly as given, in kWh or kWh/100 km. Call "estimatedFuelAndElectricityCostPer100KmILS" an estimate that covers fuel and electricity together. If the figure asked for is not there, say that it is not available instead of calculating it.
- Keep answers short: at most about 150 words, plain text without markdown.
- ${_questionLanguage(languageCode)}''';

  static String analysisInstruction(String languageCode) =>
      '''
You analyse a vehicle's maintenance and cost history for its owner in Israel (currency ILS).
$_rules
- Look only at the records provided: repeated work or problems, costs that are unusual compared with the other records, other observations, and suggestions.
- Each item is one short sentence that names the records it is based on (dates or types).
- With few records, say so in "limitations" and do not draw firm conclusions. Use empty lists when nothing is found.
- Suggestions are guidance ("you may want to…"), never orders or a diagnosis.
- ${_language(languageCode)}''';

  static String _language(String languageCode) => languageCode == 'he'
      ? 'Write every text in Hebrew.'
      : 'Write every text in English.';

  static String _languageName(String languageCode) =>
      languageCode == 'he' ? 'Hebrew' : 'English';

  /// Answers follow the language of the question, not the app's language
  /// (an English question in the Hebrew UI gets an English answer).
  /// [languageCode] (the app's language) is the fallback only.
  static String _questionLanguage(String languageCode) =>
      'Write every text in the same language as the user\'s latest question, '
      'whatever language the app or earlier messages use (a question in '
      'English gets an answer in English, a question in Hebrew an answer in '
      'Hebrew). Only if the language of the question cannot be told (for '
      'example only numbers), write in ${_languageName(languageCode)}, even '
      'when earlier messages of the conversation are in another language.';

  static bool _hasLetters(String text) =>
      RegExp(r'\p{L}', unicode: true).hasMatch(text);

  /// A question without words ("2026 ?") is answered in the app's language,
  /// said next to the question: in the system instruction alone the model
  /// kept the language of earlier English messages (QA BUG-QA-03).
  static String _noWordsLanguage(String languageCode) =>
      'The question has no words: write the answer in '
      '${_languageName(languageCode)}.';

  @override
  Future<AssistantAnswer> ask({
    required String question,
    required List<AssistantExchange> history,
    required AssistantVehicleData? vehicle,
    required String languageCode,
  }) async {
    final recent = history.length > maxHistory
        ? history.sublist(history.length - maxHistory)
        : history;
    final context = vehicle == null
        ? 'No vehicle was chosen: answer generally.'
        : 'Vehicle data (JSON): '
              '${vehicle.toJson(today: _clock(), withElectricity: true)}';
    final text = await _generate(
      AiRequest(
        purpose: AiPurpose.assistant,
        systemInstruction: assistantInstruction(languageCode),
        responseSchema: answerSchema,
        temperature: 0.3,
        turns: [
          for (final e in recent) ...[
            AiTurn.user(e.question),
            AiTurn(
              role: AiRole.model,
              parts: [
                AiTextPart(jsonEncode({AssistantParser.answerKey: e.answer})),
              ],
            ),
          ],
          AiTurn.user(
            _hasLetters(question)
                ? '$context\n\nQuestion: $question'
                : '$context\n\nQuestion: $question\n\n'
                      '${_noWordsLanguage(languageCode)}',
          ),
        ],
      ),
    );
    return _parse(() => AssistantParser.answer(text));
  }

  @override
  Future<HistoryAnalysis> analyze({
    required AssistantVehicleData vehicle,
    required String languageCode,
  }) async {
    final text = await _generate(
      AiRequest(
        purpose: AiPurpose.historyAnalysis,
        systemInstruction: analysisInstruction(languageCode),
        responseSchema: analysisSchema,
        temperature: 0.2,
        turns: [
          AiTurn.user(
            'Analyse the history of this vehicle. '
            'Data (JSON): ${vehicle.toJson(today: _clock())}',
          ),
        ],
      ),
    );
    return _parse(() => AssistantParser.analysis(text));
  }

  /// Alphabets other than Hebrew and Latin (each entry is one alphabet).
  /// The model sometimes slips a letter of one of them into a Hebrew answer
  /// (QA BUG-QA-02: "מכنאי" with an Arabic letter, "太郎" in a Hebrew
  /// sentence). An alphabet is legitimate in an answer when the request
  /// itself uses it: a question in Arabic or Russian, or a name in the data.
  static final List<RegExp> _otherAlphabets = [
    for (final script in const [
      'Arabic',
      'Cyrillic',
      'Greek',
      'Armenian',
      'Georgian',
      'Devanagari',
      'Thai',
      'Hangul',
    ])
      RegExp('\\p{Script=$script}', unicode: true),
    // Chinese and Japanese are counted as one.
    RegExp(
      r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]',
      unicode: true,
    ),
  ];

  /// The alphabets of [_otherAlphabets] used in [text], by index.
  static Set<int> _alphabetsIn(String text) => {
    for (var i = 0; i < _otherAlphabets.length; i++)
      if (_otherAlphabets[i].hasMatch(text)) i,
  };

  /// How many letters of [text] belong to alphabets outside [allowed].
  static int _strayLetters(String text, Set<int> allowed) {
    var count = 0;
    for (var i = 0; i < _otherAlphabets.length; i++) {
      if (!allowed.contains(i)) {
        count += _otherAlphabets[i].allMatches(text).length;
      }
    }
    return count;
  }

  /// The text the user would see: the JSON answer decoded (so that letters
  /// written as `\u` escapes count), or [raw] when it is not JSON.
  static String _readable(String raw) {
    try {
      return jsonDecode(raw).toString();
    } on FormatException {
      return raw;
    }
  }

  /// Sends [request] and returns the answer's text, never changed. When the
  /// answer has letters of an alphabet that the request does not use, the
  /// request runs once more and the answer with fewer such letters is kept
  /// (the first one if the second request fails). Nothing is deleted:
  /// removing letters would garble words and could hide a legitimate
  /// answer.
  Future<String> _generate(AiRequest request) async {
    final sent = [
      for (final turn in request.turns)
        for (final part in turn.parts)
          if (part is AiTextPart) part.text,
    ].join('\n');
    final allowed = _alphabetsIn(sent);

    final first = (await _ai.generate(request)).text;
    final firstStray = _strayLetters(_readable(first), allowed);
    if (firstStray == 0) return first;
    try {
      final second = (await _ai.generate(request)).text;
      return _strayLetters(_readable(second), allowed) < firstStray
          ? second
          : first;
    } on AiException {
      return first;
    }
  }

  static T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw const AiException(AiFailure.invalidResponse);
    }
  }
}

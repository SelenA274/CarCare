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
- You are not a mechanic and this is not a professional diagnosis. Give general guidance only.
- Use only general knowledge and the data provided. Never invent records, costs, dates, prices or facts about the user's vehicle. Say clearly when information is missing or uncertain.
- For any total or sum of costs (per year, per month, per category or overall), quote the values in "totals" exactly as given: the app computed them. Never add, subtract or otherwise calculate amounts yourself. If the figure asked for is not in "totals", say that it is not available instead of calculating it.
- For anything that may concern safety or a mechanical fault (brakes, steering, tyres, warning lights, smoke, leaks, overheating, noises, vibrations), recommend having the vehicle checked by a qualified mechanic, and do not tell the user it is safe to drive.
- Never ask for or repeat personal details (names, phone numbers, addresses, ID or licence plate numbers).''';

  static String assistantInstruction(String languageCode) =>
      '''
You are the CarCare assistant. You answer car questions for a vehicle owner in Israel (currency ILS).
$_rules
- When vehicle data is provided, base the answer on it and mention which records you used. When no maintenance records are provided, say that the answer is general.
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
      'example only numbers), write in ${_languageName(languageCode)}.';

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
        : 'Vehicle data (JSON): ${vehicle.toJson(today: _clock())}';
    final response = await _ai.generate(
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
          AiTurn.user('$context\n\nQuestion: $question'),
        ],
      ),
    );
    return _parse(() => AssistantParser.answer(response.text));
  }

  @override
  Future<HistoryAnalysis> analyze({
    required AssistantVehicleData vehicle,
    required String languageCode,
  }) async {
    final response = await _ai.generate(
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
    return _parse(() => AssistantParser.analysis(response.text));
  }

  static T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw const AiException(AiFailure.invalidResponse);
    }
  }
}

import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:http/http.dart' as http;

import 'ai_service.dart';

/// [AiService] backed by Google Gemini through Firebase AI Logic (Gemini
/// Developer API), as required by master PRD §11.
///
/// The Gemini key stays on Firebase's servers; the app only sends its
/// Firebase credentials. When Firebase App Check is activated (main.dart),
/// every request also carries an App Check token, so the AI endpoint is
/// protected against use outside the app.
///
/// Wrap it in a `GuardedAiService` for the timeout and call limit.
class FirebaseAiService implements AiService {
  FirebaseAiService({required this.modelName, FirebaseAI Function()? ai})
    : _ai = ai ?? FirebaseAI.googleAI;

  /// The Gemini model, e.g. `gemini-3.5-flash-lite` (set per environment).
  final String modelName;
  final FirebaseAI Function() _ai;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    final schema = request.responseSchema;
    final model = _ai().generativeModel(
      model: modelName,
      systemInstruction: request.systemInstruction == null
          ? null
          : Content.system(request.systemInstruction!),
      generationConfig: GenerationConfig(
        temperature: request.temperature,
        responseMimeType: schema == null ? null : 'application/json',
        responseSchema: schema == null ? null : toFirebaseSchema(schema),
      ),
    );
    try {
      final response = await model.generateContent([
        for (final turn in request.turns)
          Content(turn.role == AiRole.user ? 'user' : 'model', [
            for (final part in turn.parts) _part(part),
          ]),
      ]);
      final text = response.text;
      if (text == null || text.trim().isEmpty) {
        throw const AiException(AiFailure.invalidResponse);
      }
      return AiResponse(text);
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException(mapFirebaseAiError(e));
    }
  }

  static Part _part(AiPart part) => switch (part) {
    AiTextPart(:final text) => TextPart(text),
    AiFilePart(:final bytes, :final mimeType) => InlineDataPart(
      mimeType,
      bytes,
    ),
  };
}

/// Maps the provider-independent schema to Firebase AI Logic's schema.
/// Pure function, unit-tested.
Schema toFirebaseSchema(AiSchema schema) => switch (schema) {
  AiStringSchema() => Schema.string(
    description: schema.description,
    nullable: schema.nullable,
  ),
  AiNumberSchema() => Schema.number(
    description: schema.description,
    nullable: schema.nullable,
  ),
  AiBooleanSchema() => Schema.boolean(
    description: schema.description,
    nullable: schema.nullable,
  ),
  AiEnumSchema(:final values) => Schema.enumString(
    enumValues: values,
    description: schema.description,
    nullable: schema.nullable,
  ),
  AiArraySchema(:final items) => Schema.array(
    items: toFirebaseSchema(items),
    description: schema.description,
    nullable: schema.nullable,
  ),
  AiObjectSchema(:final properties) => Schema.object(
    properties: {
      for (final e in properties.entries) e.key: toFirebaseSchema(e.value),
    },
    description: schema.description,
    nullable: schema.nullable,
  ),
};

/// Maps an error thrown by Firebase AI Logic (or the network below it) to
/// an [AiFailure]. Pure function, unit-tested; the error's message is never
/// shown or logged, since it may echo request content.
AiFailure mapFirebaseAiError(Object error) => switch (error) {
  SocketException() || http.ClientException() => AiFailure.network,
  QuotaExceeded() => AiFailure.quotaExceeded,
  // Firebase AI Logic is not enabled for the project, or the request was
  // rejected as not coming from this app (App Check / API key).
  ServiceApiNotEnabled() || InvalidApiKey() => AiFailure.notConfigured,
  UnsupportedUserLocation() || ServerException() => AiFailure.unavailable,
  FirebaseAISdkException() => AiFailure.invalidResponse,
  // A plain FirebaseAIException is what the SDK throws for a blocked
  // prompt or answer.
  FirebaseAIException(:final message) when message.contains('blocked') =>
    AiFailure.blocked,
  FirebaseAIException() => AiFailure.unavailable,
  _ => AiFailure.unknown,
};

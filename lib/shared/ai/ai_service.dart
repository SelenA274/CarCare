import 'package:flutter/foundation.dart';

/// Provider-independent access to the generative AI service (master PRD
/// §11, "AI component"): Google Gemini through Firebase AI Logic, so no
/// Gemini key is ever stored in the app (NFR-03).
///
/// Shared by every AI feature: invoice scanning (INV) now, the AI assistant
/// and history analysis (AI) later. Features build an [AiRequest] and only
/// ever see [AiResponse] or an [AiException]; they never see Firebase or
/// Gemini types, so tests and local runs can use a simulated service.
///
/// Privacy (NFR-05, INV-FR-12, AI-FR-09): a request carries only what the
/// task needs. Implementations never log request or response content.
abstract interface class AiService {
  /// Sends [request] and returns the model's answer.
  ///
  /// Throws an [AiException] on any failure, including no answer within
  /// [AiRequest.timeout].
  Future<AiResponse> generate(AiRequest request);
}

/// What a request is for. Used to route simulated answers and to label
/// (content-free) debug logs; never sent to the AI service.
enum AiPurpose {
  /// INV-FR-01: extract date, type, description and cost from an invoice.
  invoiceExtraction,

  /// AI-FR-01: a car question, optionally about the selected vehicle.
  assistant,

  /// AI-FR-06: analysis of a vehicle's maintenance and expense history.
  historyAnalysis,
}

/// Who wrote a [AiTurn] in a conversation.
enum AiRole { user, model }

/// One part of a turn: text or a file.
@immutable
sealed class AiPart {
  const AiPart();
}

final class AiTextPart extends AiPart {
  const AiTextPart(this.text);
  final String text;
}

/// A file sent inline with the request (an invoice image or PDF).
final class AiFilePart extends AiPart {
  const AiFilePart({required this.bytes, required this.mimeType});
  final Uint8List bytes;

  /// `image/jpeg`, `image/png` or `application/pdf`.
  final String mimeType;
}

/// One message of the conversation sent with a request. The assistant
/// (AI-FR-09) keeps turns only in memory for the open screen.
@immutable
class AiTurn {
  const AiTurn({required this.role, required this.parts});

  AiTurn.user(String text) : this(role: AiRole.user, parts: [AiTextPart(text)]);

  final AiRole role;
  final List<AiPart> parts;
}

/// The shape of a JSON answer (structured output). Kept to what the
/// features need and mapped to the provider's schema by the
/// implementation.
@immutable
sealed class AiSchema {
  const AiSchema({this.description, this.nullable = false});

  final String? description;

  /// Whether `null` is an allowed value ("not found / not readable").
  final bool nullable;
}

final class AiStringSchema extends AiSchema {
  const AiStringSchema({super.description, super.nullable});
}

final class AiNumberSchema extends AiSchema {
  const AiNumberSchema({super.description, super.nullable});
}

final class AiBooleanSchema extends AiSchema {
  const AiBooleanSchema({super.description, super.nullable});
}

final class AiEnumSchema extends AiSchema {
  const AiEnumSchema(this.values, {super.description, super.nullable});
  final List<String> values;
}

final class AiArraySchema extends AiSchema {
  const AiArraySchema(this.items, {super.description, super.nullable});
  final AiSchema items;
}

/// An object whose properties are all present in the answer (nullable
/// properties carry `null` when the value is unknown).
final class AiObjectSchema extends AiSchema {
  const AiObjectSchema(this.properties, {super.description, super.nullable});
  final Map<String, AiSchema> properties;
}

/// NFR-02 / INV-FR-10 / AI-FR-08: without an answer within 30 s (PROPOSED
/// target) the request is reported as failed and can be retried.
const Duration aiResponseTimeout = Duration(seconds: 30);

/// One request to the AI service.
@immutable
class AiRequest {
  const AiRequest({
    required this.purpose,
    required this.turns,
    this.systemInstruction,
    this.responseSchema,
    this.temperature,
    this.timeout = aiResponseTimeout,
  });

  final AiPurpose purpose;

  /// The conversation, oldest first; the last turn is the user's.
  final List<AiTurn> turns;

  /// Fixed instructions for the model (role, rules, output format).
  final String? systemInstruction;

  /// When set, the answer is JSON in this shape.
  final AiSchema? responseSchema;

  /// Lower is more deterministic. `null` uses the model's default.
  final double? temperature;
  final Duration timeout;
}

/// The model's answer: plain text, or JSON when a schema was requested.
@immutable
class AiResponse {
  const AiResponse(this.text);
  final String text;
}

/// Provider-independent failures of an AI request. The presentation layer
/// shows a localized message for each, never internal details (NFR-12).
enum AiFailure {
  /// No connection.
  network,

  /// No answer within [AiRequest.timeout] (NFR-02).
  timeout,

  /// The service is temporarily unavailable or failed to answer.
  unavailable,

  /// The project's AI quota is used up (free tier); try again later.
  quotaExceeded,

  /// Too many requests from this app in a short time (client limit).
  rateLimited,

  /// The model refused to answer (safety filters).
  blocked,

  /// The answer could not be used (empty, or not the requested format).
  invalidResponse,

  /// AI is not set up for this environment (Firebase AI Logic not enabled,
  /// App Check rejected the app, or no AI service in this build).
  notConfigured,

  /// Anything else.
  unknown,
}

class AiException implements Exception {
  const AiException(this.failure);
  final AiFailure failure;

  /// Whether trying again may succeed (shown with a retry action).
  bool get isRetryable => failure != AiFailure.notConfigured;

  @override
  String toString() => 'AiException($failure)';
}

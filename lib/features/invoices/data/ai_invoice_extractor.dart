import 'dart:convert';

import '../../../shared/ai/ai_service.dart';
import '../../../shared/files/attachment.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../domain/invoice_extraction.dart';
import '../domain/invoice_repository.dart';

/// [InvoiceExtractor] using the shared [AiService] (Gemini through Firebase
/// AI Logic). Sends only the invoice file and fixed instructions: no user,
/// vehicle or plate data (INV-FR-12, NFR-05).
class AiInvoiceExtractor implements InvoiceExtractor {
  AiInvoiceExtractor(this._ai, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AiService _ai;
  final DateTime Function() _clock;

  /// The answer's shape. Every field may be `null` ("not readable").
  static final AiObjectSchema responseSchema = AiObjectSchema({
    InvoiceExtractionParser.dateKey: const AiStringSchema(
      nullable: true,
      description: 'Service or invoice date as YYYY-MM-DD.',
    ),
    InvoiceExtractionParser.typeKey: AiEnumSchema([
      for (final t in MaintenanceEventType.values) t.name,
    ], nullable: true),
    InvoiceExtractionParser.descriptionKey: const AiStringSchema(
      nullable: true,
      description: 'Short summary of the work done.',
    ),
    InvoiceExtractionParser.totalKey: const AiNumberSchema(
      nullable: true,
      description: 'Final total paid, including VAT.',
    ),
    InvoiceExtractionParser.currencyKey: const AiStringSchema(
      nullable: true,
      description: 'ISO 4217 code of the total, e.g. ILS.',
    ),
  });

  static const String systemInstruction = '''
You read vehicle service invoices and receipts (garage, dealer, tyre shop).
Return the fields of the JSON schema. Rules:
- Use null for any value that is missing, unreadable or uncertain. Never guess.
- date: the service date, or else the invoice date, as YYYY-MM-DD.
- type: periodicService (routine service, oil change), repair, inspection (test or check), partReplacement (tyres, battery, parts), custom (anything else).
- description: what was done, at most 200 characters, in the invoice's language. Never include names, phone numbers, addresses, ID numbers, licence plates or payment card details.
- totalCost: the final total paid including VAT, as a number without symbols.
- currency: the ISO 4217 code of totalCost (ILS for ₪, ש"ח or NIS).
If the file is not a vehicle service invoice, return null for every field.''';

  @override
  Future<InvoiceExtraction> extract(PickedAttachment file) async {
    final response = await _ai.generate(
      AiRequest(
        purpose: AiPurpose.invoiceExtraction,
        systemInstruction: systemInstruction,
        responseSchema: responseSchema,
        temperature: 0,
        turns: [
          AiTurn(
            role: AiRole.user,
            parts: [
              AiFilePart(bytes: file.bytes, mimeType: file.type.contentType),
              const AiTextPart('Extract the service details of this invoice.'),
            ],
          ),
        ],
      ),
    );
    try {
      return InvoiceExtractionParser.parse(response.text, now: _clock());
    } on FormatException {
      throw const AiException(AiFailure.invalidResponse);
    }
  }
}

/// A simulated answer for local runs and tests (no AI service is called):
/// a readable invoice dated [today] with the description and type filled
/// in and the cost marked as unreadable, so the review screen shows both
/// read and missing fields.
Future<String> simulatedInvoiceResponse(AiRequest request, {DateTime? today}) {
  final date = today ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return Future.value(
    jsonEncode({
      InvoiceExtractionParser.dateKey:
          '${date.year}-${two(date.month)}-${two(date.day)}',
      InvoiceExtractionParser.typeKey:
          MaintenanceEventType.periodicService.name,
      InvoiceExtractionParser.descriptionKey:
          'Simulated scan: oil and oil filter change',
      InvoiceExtractionParser.totalKey: null,
      InvoiceExtractionParser.currencyKey: null,
    }),
  );
}

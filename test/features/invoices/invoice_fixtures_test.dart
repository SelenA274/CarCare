// The synthetic invoices of test/fixtures/invoices (INV QA,
// docs/features/INV-invoice-scanning.md §5.2): they pass the app's own file checks, and
// the answer a correct reading gives ("model" in expected.json) becomes
// exactly what the review screen must show ("app"). No AI is called here;
// the real model is measured by integration_test/
// gemini_invoice_extraction_test.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:car_care/features/invoices/domain/invoice_extraction.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:flutter_test/flutter_test.dart';

const String _folder = 'test/fixtures/invoices';

void main() {
  final manifest = jsonDecode(
    File('$_folder/expected.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final fixtures = (manifest['fixtures'] as List<dynamic>)
      .cast<Map<String, dynamic>>();

  // The date the fixtures were made; every invoice date is before it.
  final now = DateTime(2026, 12, 15);

  test('there are fixtures in every format and both languages', () {
    expect(fixtures.map((f) => f['format']).toSet(), {'png', 'jpg', 'pdf'});
    expect(fixtures.map((f) => f['language']).toSet(), {'en', 'he'});
    expect(fixtures.map((f) => f['id']).toSet(), hasLength(fixtures.length));
  });

  for (final f in fixtures) {
    final id = f['id'] as String;
    final name = f['file'] as String;

    test('$id: the file passes the picked-file checks as ${f['format']}', () {
      final bytes = File('$_folder/$name').readAsBytesSync();
      final picked = validatePickedFile(bytes, name: name);
      expect(picked.type.extension, f['format']);
      expect(bytes.length, lessThanOrEqualTo(AttachmentRules.maxBytes));
      if (picked.type.isImage) {
        expect(validatePickedImage(bytes).type, picked.type);
      }
    });

    test('$id: a correct reading is shown as expected on the review', () {
      final model = f['model'] as Map<String, dynamic>;
      final app = f['app'] as Map<String, dynamic>;
      final shown = InvoiceExtractionParser.parse(
        jsonEncode({
          InvoiceExtractionParser.dateKey: model['date'],
          InvoiceExtractionParser.typeKey: model['type'],
          InvoiceExtractionParser.descriptionKey: 'Work done',
          InvoiceExtractionParser.totalKey: model['totalCost'],
          InvoiceExtractionParser.currencyKey: model['currency'],
        }),
        now: now,
      );
      final date = shown.date;
      expect(
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                  '${date.day.toString().padLeft(2, '0')}',
        app['date'],
      );
      expect(shown.type?.name, app['type']);
      expect(shown.costAgorot, app['costAgorot']);
    });
  }

  group('INV-AC-08 / INV-FR-02: files that must be refused', () {
    test('a PDF of exactly 10 MB is accepted, one byte more is refused', () {
      Uint8List pdfOf(int length) =>
          Uint8List(length)..setAll(0, utf8.encode('%PDF-1.7\n'));
      expect(
        validatePickedFile(pdfOf(AttachmentRules.maxBytes)).type,
        AttachmentType.pdf,
      );
      expect(
        () => validatePickedFile(pdfOf(AttachmentRules.maxBytes + 1)),
        throwsA(
          isA<DataException>().having(
            (e) => e.failure,
            'failure',
            DataFailure.fileTooLarge,
          ),
        ),
      );
    });

    test('content decides the type: a GIF, a text file or an empty file '
        'named .pdf/.png is refused', () {
      for (final bytes in [
        utf8.encode('GIF89a......'),
        utf8.encode('Invoice total 767.00 ILS'),
        <int>[],
      ]) {
        expect(
          () => validatePickedFile(
            Uint8List.fromList(bytes),
            name: 'invoice.pdf',
          ),
          throwsA(
            isA<DataException>().having(
              (e) => e.failure,
              'failure',
              DataFailure.unsupportedFileType,
            ),
          ),
        );
      }
    });

    test('a PDF is not accepted where only a photo is allowed', () {
      final pdf = File('$_folder/synthetic_g06_he_repair.pdf')
          .readAsBytesSync();
      expect(
        () => validatePickedImage(pdf),
        throwsA(
          isA<DataException>().having(
            (e) => e.failure,
            'failure',
            DataFailure.unsupportedFileType,
          ),
        ),
      );
    });
  });
}

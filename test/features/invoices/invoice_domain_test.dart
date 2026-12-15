// Invoice Scanning – extraction parsing, the AI request, storage paths and
// the scan controller, without Firebase or AI.
// Traceability: INV-FR-01/02/03/04/05/06/07/08/09/10/12, INV-AC-02/03/
// 04/05/06/07/08, INV-NFR-01/02/04/06; MNT US03 AC4 (the original invoice
// of a record, only when approved and linked to it).
import 'dart:async';
import 'dart:convert';

import 'package:car_care/features/invoices/application/invoice_scan_controller.dart';
import 'package:car_care/features/invoices/data/ai_invoice_extractor.dart';
import 'package:car_care/features/invoices/data/firestore_invoice_repository.dart';
import 'package:car_care/features/invoices/domain/invoice.dart';
import 'package:car_care/features/invoices/domain/invoice_extraction.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_files.dart';
import '../../helpers/fake_invoices.dart';
import '../../helpers/fake_record_repositories.dart';

final _now = DateTime(2026, 12, 14, 12);

String _answer({
  Object? date = '2026-12-01',
  Object? type = 'repair',
  Object? description = 'Brake pads replaced',
  Object? total = 1250.5,
  Object? currency = 'ILS',
}) => jsonEncode({
  'date': date,
  'type': type,
  'description': description,
  'totalCost': total,
  'currency': currency,
});

void main() {
  group('InvoiceExtractionParser', () {
    InvoiceExtraction parse(String text) =>
        InvoiceExtractionParser.parse(text, now: _now);

    test('INV-AC-01: reads date, type, description and cost', () {
      final e = parse(_answer());
      expect(e.date, DateTime(2026, 12, 1));
      expect(e.type, MaintenanceEventType.repair);
      expect(e.description, 'Brake pads replaced');
      expect(e.costAgorot, 125050);
      expect(e.missingFields, isEmpty);
    });

    test('INV-AC-02: null or missing values are marked as missing', () {
      final e = parse(
        jsonEncode({'date': null, 'type': null, 'description': null}),
      );
      expect(e, InvoiceExtraction.empty);
      expect(e.missingFields, InvoiceField.values.toSet());
    });

    test('invalid values are never shown as facts (NFR-13)', () {
      final e = parse(
        _answer(
          date: '2026-02-31', // not a calendar date
          type: 'oilChange', // not one of the types
          description: '   ',
          total: -5,
        ),
      );
      expect(e.missingFields, InvoiceField.values.toSet());
    });

    test('a date in the future is not accepted', () {
      expect(parse(_answer(date: '2026-12-15')).date, isNull);
      expect(parse(_answer(date: '2026-12-14')).date, DateTime(2026, 12, 14));
    });

    test('a cost in another currency is left for the user (ILS only)', () {
      expect(parse(_answer(currency: 'USD')).costAgorot, isNull);
      expect(parse(_answer(currency: 'ils')).costAgorot, 125050);
      expect(parse(_answer(currency: null)).costAgorot, 125050);
      expect(parse(_answer(total: 0)).costAgorot, 0);
      expect(parse(_answer(total: 1000001)).costAgorot, isNull);
      expect(parse(_answer(total: '120')).costAgorot, isNull);
    });

    test('description is tidied and cut to the form limit', () {
      expect(
        parse(_answer(description: '  Oil   change\n\n  filter  ')).description,
        'Oil change\nfilter',
      );
      final long = parse(_answer(description: 'x' * 800)).description!;
      expect(long.length, 500);
      expect(long.endsWith('…'), isTrue);
      // Never ends with half an emoji.
      final emoji = parse(_answer(description: '${'a' * 498}\u{1F697}tail'))
          .description!;
      expect(emoji.length, lessThanOrEqualTo(500));
      expect(emoji.codeUnitAt(emoji.length - 2), isNot(0xD83D));
    });

    test('accepts JSON wrapped in a Markdown code block', () {
      expect(
        parse('```json\n${_answer()}\n```').type,
        MaintenanceEventType.repair,
      );
    });

    test('anything but a JSON object is a format error', () {
      expect(() => parse('not json'), throwsFormatException);
      expect(() => parse('[1, 2]'), throwsFormatException);
    });
  });

  group('AiInvoiceExtractor', () {
    test('INV-FR-12: sends only the file and fixed instructions, as JSON '
        'with a schema, at temperature 0', () async {
      final ai = FakeAiService(response: _answer());
      final extraction = await AiInvoiceExtractor(
        ai,
        clock: () => _now,
      ).extract(testPngAttachment());
      expect(extraction.type, MaintenanceEventType.repair);

      final request = ai.requests.single;
      expect(request.purpose, AiPurpose.invoiceExtraction);
      expect(request.temperature, 0);
      expect(request.responseSchema, isA<AiObjectSchema>());
      expect(request.timeout, aiResponseTimeout);
      final parts = request.turns.single.parts;
      final file = parts.whereType<AiFilePart>().single;
      expect(file.mimeType, 'image/png');
      expect(file.bytes, testPngBytes);
      // No account, vehicle or plate data is ever part of the request.
      final text = [
        request.systemInstruction,
        ...parts.whereType<AiTextPart>().map((p) => p.text),
      ].join(' ');
      expect(text, isNot(contains('u1')));
      expect(text.toLowerCase(), contains('never guess'));
    });

    test('an unusable answer is reported as invalid', () async {
      final ai = FakeAiService(response: 'Sorry, I cannot read it.');
      await expectLater(
        AiInvoiceExtractor(ai).extract(testPngAttachment()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.invalidResponse,
          ),
        ),
      );
    });

    test('the simulated answer parses with one field missing', () async {
      final text = await simulatedInvoiceResponse(
        const AiRequest(purpose: AiPurpose.invoiceExtraction, turns: []),
        today: _now,
      );
      final e = InvoiceExtractionParser.parse(text, now: _now);
      expect(e.missingFields, {InvoiceField.cost});
    });
  });

  test('invoice files are stored in the invoice folder of the vehicle', () {
    final path = InvoiceStoragePaths.newFilePath(
      'u1',
      'v1',
      'inv1',
      AttachmentType.pdf,
    );
    expect(
      path,
      matches(
        RegExp(r'^users/u1/vehicles/v1/invoices/inv1/[A-Za-z0-9]{20}\.pdf$'),
      ),
    );
  });

  group('Original invoice of a record (MNT US03 AC4)', () {
    const folder = 'users/u1/vehicles/v1/invoices/inv1';
    const name = 'abcdefghij0123456789';

    bool isFileOf(String path, [AttachmentType type = AttachmentType.png]) =>
        InvoiceStoragePaths.isFileOf(
          path,
          ownerId: 'u1',
          vehicleId: 'v1',
          invoiceId: 'inv1',
          type: type,
        );

    test('only a file in the invoice\'s own folder, with its type, is '
        'accepted', () {
      expect(isFileOf('$folder/$name.png'), isTrue);
      expect(isFileOf('$folder/$name.pdf', AttachmentType.pdf), isTrue);
      expect(isFileOf('$folder/$name.pdf'), isFalse); // wrong type
      expect(isFileOf('$folder/short.png'), isFalse);
      expect(isFileOf('$folder/sub/$name.png'), isFalse);
      expect(isFileOf('$folder/../inv2/$name.png'), isFalse);
      expect(isFileOf('users/u2/vehicles/v1/invoices/inv1/$name.png'), isFalse);
      expect(isFileOf('users/u1/vehicles/v2/invoices/inv1/$name.png'), isFalse);
      expect(isFileOf('users/u1/vehicles/v1/invoices/inv2/$name.png'), isFalse);
      expect(
        isFileOf('users/u1/vehicles/v1/maintenance/inv1/$name.png'),
        isFalse,
      );
      expect(isFileOf('https://example.test/$name.png'), isFalse);
      expect(
        isFileOf(
          InvoiceStoragePaths.newFilePath(
            'u1',
            'v1',
            'inv1',
            AttachmentType.jpeg,
          ),
        ),
        isFalse, // png expected
      );
      expect(
        isFileOf(
          InvoiceStoragePaths.newFilePath(
            'u1',
            'v1',
            'inv1',
            AttachmentType.jpeg,
          ),
          AttachmentType.jpeg,
        ),
        isTrue,
      );
    });

    Map<String, dynamic> stored({
      Object? status = 'approved',
      Object? recordId = 'inv1',
      Object? path = '$folder/$name.png',
      Object? type = 'png',
      Object? size = 2048,
      Object? fileName,
      Object? ownerId = 'u1',
      Object? vehicleId = 'v1',
    }) => {
      'status': status,
      'maintenanceRecordId': recordId,
      'filePath': path,
      'fileType': type,
      'fileSize': size,
      'fileName': fileName,
      'ownerId': ownerId,
      'vehicleId': vehicleId,
    };

    InvoiceFile? linked(
      Map<String, dynamic>? data, {
      String recordId = 'inv1',
    }) => InvoiceMapper.linkedFileOf(
      data,
      ownerId: 'u1',
      vehicleId: 'v1',
      invoiceId: 'inv1',
      recordId: recordId,
    );

    test('an approved invoice linked to the record gives its file', () {
      expect(
        linked(stored()),
        const InvoiceFile(
          path: '$folder/$name.png',
          type: AttachmentType.png,
          sizeBytes: 2048,
        ),
      );
      expect(
        linked(
          stored(path: '$folder/$name.pdf', type: 'pdf', fileName: 'a.pdf'),
        )?.name,
        'a.pdf',
      );
    });

    test('anything else gives nothing (shown as "no longer available")', () {
      expect(linked(null), isNull);
      expect(linked(stored(status: 'pending', recordId: null)), isNull);
      expect(linked(stored(status: 'rejected', recordId: null)), isNull);
      expect(linked(stored(), recordId: 'other'), isNull);
      expect(linked(stored(ownerId: 'u2')), isNull);
      expect(linked(stored(vehicleId: 'v2')), isNull);
      expect(linked(stored(type: 'gif')), isNull);
      expect(linked(stored(type: 'pdf')), isNull); // path is .png
      expect(
        linked(stored(path: 'users/u2/vehicles/v1/invoices/inv1/$name.png')),
        isNull,
      );
      expect(linked(stored(path: 42)), isNull);
      expect(linked(stored(size: 0)), isNull);
      expect(linked(stored(size: '2048')), isNull);
      expect(linked(stored(fileName: 7)), isNull);
    });

    test('the fake repository follows the same rule', () async {
      final repo = FakeInvoiceRepository(
        maintenance: FakeMaintenanceRepository(),
      );
      const file = InvoiceFile(
        path: '$folder/$name.png',
        type: AttachmentType.png,
        sizeBytes: 10,
      );
      await repo.createPending(
        ownerId: 'u1',
        vehicleId: 'v1',
        invoiceId: 'inv1',
        file: file,
      );
      Future<InvoiceFile> read() => repo.linkedFile(
        ownerId: 'u1',
        vehicleId: 'v1',
        invoiceId: 'inv1',
        recordId: 'inv1',
      );
      await expectLater(
        read(),
        throwsA(
          isA<DataException>().having(
            (e) => e.failure,
            'failure',
            DataFailure.notFound,
          ),
        ),
      );
      await repo.approve(
        ownerId: 'u1',
        vehicleId: 'v1',
        invoiceId: 'inv1',
        details: MaintenanceDetails(
          date: DateTime(2026, 12, 1),
          type: MaintenanceEventType.repair,
        ),
      );
      expect(await read(), file);
    });
  });

  group('InvoiceScanController', () {
    late FakeMaintenanceRepository maintenance;
    late FakeInvoiceScanning scanning;
    late FakeFileStore files;
    late FakeAttachmentPicker picker;

    InvoiceScanController create({bool withFiles = true, bool? consent}) {
      maintenance = FakeMaintenanceRepository();
      scanning = FakeInvoiceScanning(
        maintenance: maintenance,
        ai: FakeAiService(response: _answer()),
        consent: consent,
      );
      files = FakeFileStore();
      picker = FakeAttachmentPicker()..result = testPngAttachment();
      final c = InvoiceScanController(
        services: scanning.services,
        fileStore: withFiles ? files : null,
        picker: picker,
        ownerId: 'u1',
        vehicleId: 'v1',
      );
      addTearDown(c.dispose);
      return c;
    }

    final details = MaintenanceDetails(
      type: MaintenanceEventType.repair,
      date: DateTime(2026, 12, 1),
      description: 'Brake pads replaced',
      costAgorot: 125050,
    );

    test('INV-AC-06: first scan shows the notice before anything is sent; '
        'with consent it is uploaded, recorded as pending and read', () async {
      final c = create();
      await c.pick(InvoiceSource.camera);
      expect(c.step, InvoiceScanStep.consent);
      expect(scanning.ai.requests, isEmpty);
      expect(files.files, isEmpty);

      await c.answerConsent(granted: true);
      expect(scanning.consent.saved, [true]);
      expect(c.step, InvoiceScanStep.review);
      expect(c.extraction!.type, MaintenanceEventType.repair);
      expect(
        files.files.keys.single,
        startsWith('users/u1/vehicles/v1/invoices/'),
      );
      final invoice = scanning.invoices.invoices[c.invoiceId]!;
      expect(invoice.status, InvoiceReviewStatus.pending);
      expect(invoice.file.path, files.files.keys.single);
      expect(invoice.file.sizeBytes, testPngBytes.length);
      // INV-AC-03: nothing is recorded before confirmation.
      expect(maintenance.records('u1', 'v1'), isEmpty);
    });

    test(
      'INV-AC-07: after consent was given, the notice is not shown',
      () async {
        final c = create(consent: true);
        await c.pick(InvoiceSource.files);
        expect(c.step, InvoiceScanStep.review);
        expect(scanning.consent.saved, isEmpty);
        expect(picker.fileRequests, 1);
      },
    );

    test('INV-FR-08: without consent nothing is sent or stored; the answer '
        'is saved and manual entry is offered', () async {
      final c = create();
      await c.pick(InvoiceSource.gallery);
      await c.answerConsent(granted: false);
      expect(c.step, InvoiceScanStep.declined);
      expect(scanning.consent.saved, [false]);
      expect(scanning.ai.requests, isEmpty);
      expect(files.files, isEmpty);
      expect(scanning.invoices.invoices, isEmpty);

      // The notice is asked again next time (consent is still "no").
      c.restart();
      expect(c.step, InvoiceScanStep.choose);
      await c.pick(InvoiceSource.gallery);
      expect(c.step, InvoiceScanStep.consent);
    });

    test('INV-AC-04: confirming creates one record linked to the invoice '
        'and approves it; a second confirm changes nothing', () async {
      final c = create(consent: true);
      await c.pick(InvoiceSource.camera);
      expect(await c.confirm(details), isTrue);
      expect(c.step, InvoiceScanStep.saved);
      final record = maintenance.records('u1', 'v1').single;
      expect(record.id, c.invoiceId);
      expect(record.source, MaintenanceSource.invoice);
      expect(record.invoiceId, c.invoiceId);
      expect(record.details, details);
      expect(
        scanning.invoices.invoices[c.invoiceId]!.status,
        InvoiceReviewStatus.approved,
      );
      expect(await c.confirm(details), isFalse);
      expect(maintenance.records('u1', 'v1'), hasLength(1));
      // Leaving after saving does not reject the invoice.
      c.discard();
      expect(scanning.invoices.rejectCalls, 0);
    });

    test('INV-AC-03: leaving the review rejects the invoice and creates no '
        'record', () async {
      final c = create(consent: true);
      await c.pick(InvoiceSource.camera);
      c.discard();
      await Future<void>.delayed(Duration.zero);
      expect(
        scanning.invoices.invoices[c.invoiceId]!.status,
        InvoiceReviewStatus.rejected,
      );
      expect(maintenance.records('u1', 'v1'), isEmpty);
    });

    test('a failed save keeps the review for retry', () async {
      final c = create(consent: true);
      await c.pick(InvoiceSource.camera);
      scanning.invoices.approveFailure = DataFailure.network;
      expect(await c.confirm(details), isFalse);
      expect(c.step, InvoiceScanStep.review);
      expect(c.saveFailure, DataFailure.network);
      scanning.invoices.approveFailure = null;
      expect(await c.confirm(details), isTrue);
      expect(maintenance.records('u1', 'v1'), hasLength(1));
    });

    test('NFR-09: a double tap on "Confirm and save" sends one save and '
        'creates one record', () async {
      final c = create(consent: true);
      await c.pick(InvoiceSource.camera);
      final first = c.confirm(details);
      final second = c.confirm(details); // while the first is running
      expect(await second, isFalse);
      expect(await first, isTrue);
      expect(scanning.invoices.approveCalls, 1);
      expect(maintenance.records('u1', 'v1'), hasLength(1));
    });

    test(
      'recording the invoice failed after the upload: the retry does not '
      'upload again and nothing reaches the AI before it is recorded',
      () async {
        final c = create(consent: true);
        scanning.invoices.createFailure = DataFailure.network;
        await c.pick(InvoiceSource.camera);
        expect(c.step, InvoiceScanStep.processing);
        expect(c.dataFailure, DataFailure.network);
        expect(c.aiFailure, isNull);
        expect(scanning.ai.requests, isEmpty);
        expect(files.uploadCalls, 1);

        scanning.invoices.createFailure = null;
        await c.retry();
        expect(c.step, InvoiceScanStep.review);
        expect(files.uploadCalls, 1);
        expect(scanning.invoices.invoices, hasLength(1));
        expect(scanning.ai.requests, hasLength(1));
      },
    );

    test('INV-FR-10: an AI failure offers retry; the retry does not upload '
        'or record the invoice again', () async {
      final c = create(consent: true);
      scanning.ai.failure = AiFailure.timeout;
      await c.pick(InvoiceSource.camera);
      expect(c.step, InvoiceScanStep.processing);
      expect(c.aiFailure, AiFailure.timeout);

      scanning.ai.failure = null;
      await c.retry();
      expect(c.step, InvoiceScanStep.review);
      expect(files.uploadCalls, 1);
      expect(scanning.invoices.createCalls, 1);
      expect(scanning.invoices.invoices, hasLength(1));
    });

    test('INV-FR-02: an upload failure is shown, nothing is sent to the AI, '
        'and a retry reuses the same invoice id', () async {
      final c = create(consent: true);
      files.uploadFailure = DataFailure.network;
      await c.pick(InvoiceSource.camera);
      expect(c.dataFailure, DataFailure.network);
      expect(scanning.ai.requests, isEmpty);
      final id = c.invoiceId;

      files.uploadFailure = null;
      await c.retry();
      expect(c.step, InvoiceScanStep.review);
      expect(c.invoiceId, id);
    });

    test('INV-AC-05 / AC-08: a denied camera or a bad file is reported and '
        'nothing is sent', () async {
      final c = create(consent: true);
      picker.failure = DataFailure.cameraUnavailable;
      await c.pick(InvoiceSource.camera);
      expect(c.pickFailure, DataFailure.cameraUnavailable);
      expect(c.step, InvoiceScanStep.choose);

      picker.failure = DataFailure.fileTooLarge;
      await c.pick(InvoiceSource.files);
      expect(c.pickFailure, DataFailure.fileTooLarge);
      expect(scanning.ai.requests, isEmpty);
      expect(files.files, isEmpty);
    });

    test('cancelling the picker changes nothing', () async {
      final c = create();
      picker.result = null;
      await c.pick(InvoiceSource.gallery);
      expect(c.step, InvoiceScanStep.choose);
      expect(scanning.consent.readCalls, 0);
    });

    test('a failed consent check can be retried', () async {
      final c = create(consent: true);
      scanning.consent.readFailure = DataFailure.network;
      await c.pick(InvoiceSource.camera);
      expect(c.step, InvoiceScanStep.checkingConsent);
      expect(c.dataFailure, DataFailure.network);
      scanning.consent.readFailure = null;
      await c.retry();
      expect(c.step, InvoiceScanStep.review);
    });

    test('INV-FR-12: without secure file storage scanning is unavailable', () {
      final c = create(withFiles: false);
      expect(c.isAvailable, isFalse);
    });

    test(
      'NFR-02: the loading state is shown while the AI is reading',
      () async {
        final c = create(consent: true);
        scanning.ai.gate = Completer<void>();
        final done = c.pick(InvoiceSource.camera);
        await Future<void>.delayed(Duration.zero);
        expect(c.step, InvoiceScanStep.processing);
        expect(c.stage, InvoiceProcessingStage.reading);
        scanning.ai.gate!.complete();
        await done;
        expect(c.step, InvoiceScanStep.review);
      },
    );

    test('leaving during the upload sends nothing to the AI and rejects '
        'the invoice', () async {
      maintenance = FakeMaintenanceRepository();
      scanning = FakeInvoiceScanning(
        maintenance: maintenance,
        ai: FakeAiService(response: _answer()),
        consent: true,
      );
      final slowFiles = _SlowFileStore();
      final c = InvoiceScanController(
        services: scanning.services,
        fileStore: slowFiles,
        picker: FakeAttachmentPicker()..result = testPngAttachment(),
        ownerId: 'u1',
        vehicleId: 'v1',
      );
      final done = c.pick(InvoiceSource.camera);
      await Future<void>.delayed(Duration.zero);
      expect(c.stage, InvoiceProcessingStage.uploading);
      c
        ..discard()
        ..dispose();
      slowFiles.gate.complete();
      await done;
      await Future<void>.delayed(Duration.zero);
      expect(scanning.ai.requests, isEmpty);
      expect(
        scanning.invoices.invoices.values.single.status,
        InvoiceReviewStatus.rejected,
      );
    });

    test(
      'the vehicle can be changed only before the invoice is sent',
      () async {
        final c = create(consent: true);
        c.selectVehicle('v2');
        expect(c.vehicleId, 'v2');
        await c.pick(InvoiceSource.camera);
        c.selectVehicle('v1');
        expect(c.vehicleId, 'v2');
        expect(scanning.invoices.invoices[c.invoiceId]!.vehicleId, 'v2');
      },
    );
  });
}

class _SlowFileStore extends FakeFileStore {
  final gate = Completer<void>();

  @override
  Future<void> upload(String path, PickedAttachment attachment) async {
    await gate.future;
    return super.upload(path, attachment);
  }
}

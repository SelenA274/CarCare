// Maintenance Log domain: validation, ordering, next-service suggestion,
// attachment paths and the Firestore mapping.
// Traceability: MNT-FR-01/02 (type and date required, optional fields),
// MNT-FR-04 (cost), MNT-FR-05 (newest first), MNT-FR-07 (attachment),
// MNT-FR-08 (source), FR-036 (next service +6 months).
import 'dart:math';

import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_rules.dart';
import 'package:car_care/features/maintenance/domain/maintenance_validators.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:flutter_test/flutter_test.dart';

MaintenanceRecord record(String id, DateTime date, {DateTime? createdAt}) =>
    MaintenanceRecord(
      id: id,
      vehicleId: 'v1',
      details: MaintenanceDetails(
        type: MaintenanceEventType.repair,
        date: date,
      ),
      createdAt: createdAt,
    );

void main() {
  group('MaintenanceValidators', () {
    test('type and date are required; the date is not in the future', () {
      final now = DateTime(2026, 12, 14);
      expect(
        MaintenanceValidators.type(null),
        MaintenanceFieldError.typeRequired,
      );
      expect(
        MaintenanceValidators.date(null),
        MaintenanceFieldError.dateRequired,
      );
      expect(
        MaintenanceValidators.date(DateTime(2026, 12, 15), now: now),
        MaintenanceFieldError.dateInFuture,
      );
      expect(MaintenanceValidators.date(now, now: now), isNull);
    });

    test('odometer and cost are optional; cost may be 0', () {
      expect(MaintenanceValidators.odometer(''), isNull);
      expect(
        MaintenanceValidators.odometer('1.5'),
        MaintenanceFieldError.odometerInvalid,
      );
      expect(
        MaintenanceValidators.odometer('2000001'),
        MaintenanceFieldError.odometerTooLarge,
      );
      expect(MaintenanceValidators.cost(''), isNull);
      expect(MaintenanceValidators.cost('0'), isNull);
      expect(
        MaintenanceValidators.cost('-5'),
        MaintenanceFieldError.costNegative,
      );
      expect(
        MaintenanceValidators.cost('1.234'),
        MaintenanceFieldError.costTooManyDecimals,
      );
      expect(
        MaintenanceValidators.cost('x'),
        MaintenanceFieldError.costInvalid,
      );
    });

    test('buildDetails: empty optional fields are null', () {
      final d = MaintenanceValidators.buildDetails(
        type: MaintenanceEventType.custom,
        date: DateTime(2026, 11, 2, 15),
        odometer: '',
        description: '  ',
        cost: '',
      );
      expect(d.date, DateTime(2026, 11, 2));
      expect(d.odometerKm, isNull);
      expect(d.description, isNull);
      expect(d.costAgorot, isNull);
      final full = MaintenanceValidators.buildDetails(
        type: MaintenanceEventType.periodicService,
        date: DateTime(2026, 11, 2),
        odometer: '52000',
        description: ' Oil ',
        cost: '450,50',
      );
      expect(full.odometerKm, 52000);
      expect(full.description, 'Oil');
      expect(full.costAgorot, 45050);
    });
  });

  test('history is newest first, then by creation', () {
    final list = [
      record('old', DateTime(2026, 1, 1)),
      record('a', DateTime(2026, 5, 1), createdAt: DateTime(2026, 5, 1, 8)),
      record('b', DateTime(2026, 5, 1), createdAt: DateTime(2026, 5, 1, 9)),
    ]..sort(MaintenanceRecord.newestFirst);
    expect(list.map((r) => r.id), ['b', 'a', 'old']);
    final totals = MaintenanceTotals.of([
      MaintenanceRecord(
        id: 'x',
        vehicleId: 'v1',
        details: MaintenanceDetails(
          type: MaintenanceEventType.repair,
          date: DateTime(2026),
          costAgorot: 100,
        ),
      ),
      record('y', DateTime(2026)),
    ]);
    expect(totals.count, 2);
    expect(totals.costAgorot, 100);
  });

  test('next service is suggested 6 months later, clamped to month end', () {
    expect(
      MaintenanceRules.suggestedNextService(DateTime(2026, 5, 10)),
      DateTime(2026, 11, 10),
    );
    expect(
      MaintenanceRules.suggestedNextService(DateTime(2026, 8, 31)),
      DateTime(2027, 2, 28),
    );
  });

  test('attachment paths stay inside the record folder', () {
    final path = MaintenanceRules.newAttachmentPath(
      'u1',
      'v1',
      'm1',
      AttachmentType.pdf,
      random: Random(1),
    );
    expect(
      RegExp(r'^users/u1/vehicles/v1/maintenance/m1/[A-Za-z0-9]{20}\.pdf$')
          .hasMatch(path),
      isTrue,
      reason: path,
    );
  });

  group('MaintenanceMapper', () {
    test('round trip with an attachment', () {
      final details = MaintenanceDetails(
        type: MaintenanceEventType.partReplacement,
        date: DateTime(2026, 11, 2),
        odometerKm: 52000,
        description: 'Brake pads',
        costAgorot: 80000,
      );
      const attachment = MaintenanceAttachment(
        path: 'users/u1/vehicles/v1/maintenance/m1/abcdefghijABCDEFGHIJ.pdf',
        type: AttachmentType.pdf,
        sizeBytes: 2048,
        name: 'invoice.pdf',
      );
      final map = {
        ...MaintenanceMapper.toMap(details, attachment),
        'vehicleId': 'v1',
        'source': 'invoice',
        'invoiceId': 'inv1',
      };
      final r = MaintenanceMapper.fromMap('m1', map)!;
      expect(r.details, details);
      expect(r.attachment, attachment);
      expect(r.source, MaintenanceSource.invoice);
      expect(r.invoiceId, 'inv1');
    });

    test('a missing source reads as manual; invalid documents are null', () {
      final map = MaintenanceMapper.toMap(
        MaintenanceDetails(
          type: MaintenanceEventType.inspection,
          date: DateTime(2026, 11, 2),
        ),
        null,
      );
      final r = MaintenanceMapper.fromMap('m1', map)!;
      expect(r.source, MaintenanceSource.manual);
      expect(r.attachment, isNull);
      expect(MaintenanceMapper.fromMap('m1', {'type': 'wash'}), isNull);
    });

    test('a long file name is shortened, keeping the extension', () {
      final map = MaintenanceMapper.toMap(
        MaintenanceDetails(
          type: MaintenanceEventType.repair,
          date: DateTime(2026, 11, 2),
        ),
        MaintenanceAttachment(
          path: 'p',
          type: AttachmentType.pdf,
          sizeBytes: 1,
          name: '${'x' * 300}.pdf',
        ),
      );
      final name = map['attachmentName']! as String;
      expect(name.length, MaintenanceMapper.attachmentNameMaxLength);
      expect(name.endsWith('.pdf'), isTrue);
    });
  });
}

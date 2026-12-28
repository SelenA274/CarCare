// Invoice Scanning through the real screens (SCR-02 → SCR-12 → SCR-06),
// backed by in-memory repositories and a fake AI service (no Firebase, no
// network, nothing sent to an AI service).
// Traceability: INV-FR-01/03/04/05/06/07/08/09/10/11, INV-AC-01/02/03/
// 04/05/06/07/10, INV-NFR-05/08; NFR-07 (not by colour only), NFR-17.
import 'dart:convert';

import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/invoices/domain/invoice.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/presentation/maintenance_messages.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/presentation/ai_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_files.dart';
import '../../helpers/fake_invoices.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

const _en = Locale('en');
const _he = Locale('he');

String _answer({String? type = 'repair', Object? total = 1250.5}) {
  final d = CalendarDate.format(
    CalendarDate.today().subtract(const Duration(days: 3)),
  );
  return jsonEncode({
    'date': d,
    'type': type,
    'description': 'Brake pads replaced',
    'totalCost': total,
    'currency': 'ILS',
  });
}

class _Harness {
  _Harness({bool? consent, String? answer}) {
    scanning = FakeInvoiceScanning(
      maintenance: maintenance,
      ai: FakeAiService(response: answer ?? _answer()),
      consent: consent,
    );
  }

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository(
    initial: [testVehicle(id: 'v1', createdAt: DateTime(2025))],
  );
  final reminders = FakeReminderRepository();
  late final maintenance = FakeMaintenanceRepository(reminders: reminders);
  final fileStore = FakeFileStore();
  final picker = FakeAttachmentPicker()..result = testPngAttachment();
  late final FakeInvoiceScanning scanning;
  late AppLocalizations l10n;

  Future<void> start(
    WidgetTester tester, {
    Locale locale = _en,
    bool withScanning = true,
    bool withFiles = true,
    Size size = PhoneSizes.large,
    ThemeMode? dark,
  }) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    l10n = await l10nFor(locale);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: locale,
      size: size,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        fileStore: fileStore,
        withFileStore: withFiles,
        picker: picker,
        maintenance: maintenance,
        reminders: reminders,
        invoiceScanning: withScanning ? scanning.services : null,
      ),
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openScan(WidgetTester tester) =>
    openFromNav(tester, 'add.scanInvoice');

void main() {
  testWidgets('INV-AC-10 / AC-06 / AC-01 / AC-04: from the dashboard, '
      'consent, review and confirm create a record "From invoice"', (
    tester,
  ) async {
    final h = _Harness();
    await h.start(tester);

    await _openScan(tester);
    expect(find.text(h.l10n.invoiceScanTitle), findsWidgets);
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));

    // First scan: the privacy notice, before anything is sent.
    expect(find.byKey(const Key('invoice.privacyNotice')), findsOneWidget);
    expect(find.textContaining('Google Gemini'), findsOneWidget);
    expect(h.scanning.ai.requests, isEmpty);
    await _tap(tester, find.byKey(const Key('invoice.consentAgree')));

    // Review: the values read, editable, nothing saved yet.
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);
    expect(find.byKey(const Key('invoice.preview')), findsOneWidget);
    expect(find.text('Brake pads replaced'), findsOneWidget);
    expect(find.text('1250.5'), findsOneWidget);
    expect(find.byKey(const Key('invoice.aiNotice')), findsOneWidget);
    expect(find.text(h.l10n.invoiceFieldNotRead), findsNothing);
    expect(h.maintenance.records('u1', 'v1'), isEmpty);

    // The user corrects the cost, then confirms.
    await tester.enterText(find.byKey(const Key('invoice.cost')), '1300');
    await _tap(tester, find.byKey(const Key('invoice.confirmSave')));

    final record = h.maintenance.records('u1', 'v1').single;
    expect(record.source, MaintenanceSource.invoice);
    expect(record.invoiceId, record.id);
    expect(record.details.type, MaintenanceEventType.repair);
    expect(record.details.costAgorot, 130000);
    expect(record.details.description, 'Brake pads replaced');
    expect(
      h.scanning.invoices.invoices[record.id]!.status,
      InvoiceReviewStatus.approved,
    );
    expect(find.byKey(const Key('invoice.saved')), findsOneWidget);
    expect(find.byKey(const Key('dashboard.monthExpenses')), findsOneWidget);
  });

  testWidgets('INV-AC-02: missing fields are marked with text and must be '
      'filled in before saving', (tester) async {
    final h = _Harness(
      consent: true,
      answer: jsonEncode({
        'date': null,
        'type': null,
        'description': 'Tyre change',
        'totalCost': null,
        'currency': null,
      }),
    );
    await h.start(tester);
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.chooseFile')));

    // INV-AC-07: consent was given before, so no notice.
    expect(find.byKey(const Key('invoice.privacyNotice')), findsNothing);
    expect(find.byKey(const Key('invoice.notRead.type')), findsOneWidget);
    expect(find.byKey(const Key('invoice.notRead.date')), findsOneWidget);
    expect(find.byKey(const Key('invoice.notRead.cost')), findsOneWidget);
    expect(find.byKey(const Key('invoice.notRead.description')), findsNothing);
    expect(find.text(h.l10n.invoiceFieldNotRead), findsNWidgets(3));
    expect(find.textContaining(h.l10n.invoiceMissingCount(3)), findsOneWidget);

    // Required fields block saving.
    await _tap(tester, find.byKey(const Key('invoice.confirmSave')));
    expect(h.scanning.invoices.approveCalls, 0);

    await _tap(tester, find.byKey(const Key('invoice.type')));
    await tester.tap(
      find
          .text(
            h.l10n.maintenanceTypeLabel(MaintenanceEventType.partReplacement),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('invoice.date')));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('invoice.confirmSave')));

    final record = h.maintenance.records('u1', 'v1').single;
    expect(record.details.type, MaintenanceEventType.partReplacement);
    expect(record.details.date, CalendarDate.today());
    expect(record.details.costAgorot, isNull);
  });

  testWidgets('INV-AC-03: leaving the review asks first and creates no '
      'record', (tester) async {
    final h = _Harness(consent: true);
    await h.start(tester);
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.chooseImage')));
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);

    // Back: asks; "Keep reviewing" stays.
    final back = find.byType(BackButton);
    await _tap(tester, back);
    expect(find.byKey(const Key('invoice.discardDialog')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('invoice.keepReviewing')));
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);

    await _tap(tester, back);
    await _tap(tester, find.byKey(const Key('invoice.discardConfirm')));
    expect(find.byKey(const Key('dashboard.monthExpenses')), findsOneWidget);
    expect(h.maintenance.records('u1', 'v1'), isEmpty);
    final invoice = h.scanning.invoices.invoices.values.single;
    expect(invoice.status, InvoiceReviewStatus.rejected);

    // "Cancel without saving" leaves directly.
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.chooseImage')));
    await _tap(tester, find.byKey(const Key('invoice.cancel')));
    expect(find.byKey(const Key('dashboard.monthExpenses')), findsOneWidget);
    expect(h.maintenance.records('u1', 'v1'), isEmpty);
  });

  testWidgets('INV-FR-08: declining sends nothing and offers manual entry, '
      'which opens the maintenance form', (tester) async {
    final h = _Harness();
    await h.start(tester);
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));
    await _tap(tester, find.byKey(const Key('invoice.consentDecline')));

    expect(find.byKey(const Key('invoice.declined')), findsOneWidget);
    expect(h.scanning.ai.requests, isEmpty);
    expect(h.fileStore.files, isEmpty);
    expect(h.scanning.consent.saved, [false]);

    await _tap(tester, find.byKey(const Key('invoice.manualEntry')));
    expect(find.byKey(const Key('maintenanceForm.save')), findsOneWidget);
  });

  testWidgets('INV-AC-05: a denied camera explains and offers a file or '
      'manual entry', (tester) async {
    final h = _Harness(consent: true);
    await h.start(tester);
    await _openScan(tester);
    h.picker.failure = DataFailure.cameraUnavailable;
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));

    expect(find.text(h.l10n.invoiceCameraDenied), findsOneWidget);
    expect(find.byKey(const Key('invoice.chooseFile')), findsOneWidget);
    expect(find.byKey(const Key('invoice.manualEntry')), findsOneWidget);

    h.picker.failure = null;
    await _tap(tester, find.byKey(const Key('invoice.chooseFile')));
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);
  });

  testWidgets('INV-FR-10 / INV-NFR-05: an AI failure shows a clear message '
      'with retry and manual entry, and the app keeps working', (tester) async {
    final h = _Harness(consent: true);
    h.scanning.ai.failure = AiFailure.timeout;
    await h.start(tester);
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));

    expect(
      find.text(
        h.l10n.invoiceReadFailed(h.l10n.aiFailureMessage(AiFailure.timeout)),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('invoice.manualEntry')), findsOneWidget);

    h.scanning.ai.failure = null;
    await _tap(tester, find.byKey(const Key('invoice.retry')));
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);
    expect(h.fileStore.uploadCalls, 1);
  });

  // BUG-F7-01: what the user sees for the failures the fixed mapping gives.
  for (final (failure, retry) in [
    (AiFailure.network, true),
    (AiFailure.notConfigured, false),
  ]) {
    testWidgets('BUG-F7-01: a ${failure.name} failure is never shown as a '
        'success; retry ${retry ? 'is' : 'is not'} offered, manual entry '
        'always', (tester) async {
      final h = _Harness(consent: true);
      h.scanning.ai.failure = failure;
      await h.start(tester);
      await _openScan(tester);
      await _tap(tester, find.byKey(const Key('invoice.takePhoto')));

      expect(
        find.text(h.l10n.invoiceReadFailed(h.l10n.aiFailureMessage(failure))),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('invoice.retry')),
        retry ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(const Key('invoice.manualEntry')), findsOneWidget);
      expect(find.byKey(const Key('invoice.confirmSave')), findsNothing);
      expect(h.maintenance.records('u1', 'v1'), isEmpty);
    });
  }

  testWidgets('a periodic service from an invoice offers the next-service '
      'reminder, like the form (FR-036)', (tester) async {
    final h = _Harness(consent: true, answer: _answer(type: 'periodicService'));
    await h.start(tester);
    await _openScan(tester);
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));
    await _tap(tester, find.byKey(const Key('invoice.confirmSave')));

    expect(find.byKey(const Key('nextService.dialog')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('nextService.accept')));
    final record = h.maintenance.records('u1', 'v1').single;
    expect(h.reminders.reminders.keys, [record.id]);
  });

  testWidgets(
    'without an AI service, scanning explains that it is unavailable',
    (tester) async {
      final h = _Harness();
      await h.start(tester, withScanning: false);
      await _openScan(tester);
      expect(find.text(h.l10n.serviceUnavailable), findsOneWidget);
      await _tap(tester, find.byKey(const Key('service.unavailableClose')));
      // The other records are still available.
      await openFromNav(tester, 'add.maintenance');
      expect(find.byKey(const Key('service.unavailable')), findsNothing);
    },
  );

  testWidgets('INV-FR-12: without secure file storage scanning explains it '
      'and offers manual entry only', (tester) async {
    final h = _Harness(consent: true);
    await h.start(tester, withFiles: false);
    await _openScan(tester);
    expect(find.byKey(const Key('invoice.unavailable')), findsOneWidget);
    expect(find.byKey(const Key('invoice.takePhoto')), findsNothing);
    expect(find.byKey(const Key('invoice.manualEntry')), findsOneWidget);
  });

  testWidgets('INV-NFR-08: Hebrew, right to left, on a small phone with '
      'large text', (tester) async {
    final h = _Harness();
    await h.start(tester, locale: _he, size: PhoneSizes.small);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    await _openScan(tester);
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('invoice.vehicle'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text(h.l10n.invoiceScanTitle), findsWidgets);
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));
    expect(find.text(h.l10n.invoicePrivacyTitle), findsOneWidget);
    await _tap(tester, find.byKey(const Key('invoice.consentAgree')));
    expect(find.text(h.l10n.invoiceConfirmSave), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NFR-07: the scan and review screens meet the tap-target and '
      'label guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    final h = _Harness(consent: true);
    await h.start(tester);
    await _openScan(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _tap(tester, find.byKey(const Key('invoice.takePhoto')));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}

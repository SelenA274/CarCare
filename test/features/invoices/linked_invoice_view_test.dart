// The original invoice on the maintenance details screen (SCR-06), for a
// record created from an invoice. In-memory repositories and file store; no
// Firebase, no network.
// Traceability: MNT US03 AC4 / MNT-FR (record "From invoice" with the link
// to the invoice), INV-FR-06, INV-FR-12 (owner-only, private download),
// NFR-07 (not by colour only), NFR-17.
import 'dart:typed_data';

import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/invoices/domain/invoice.dart';
import 'package:car_care/features/invoices/presentation/linked_invoice_view.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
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

const _imagePath =
    'users/u1/vehicles/v1/invoices/inv1/abcdefghij0123456789.png';
const _pdfPath = 'users/u1/vehicles/v1/invoices/inv1/abcdefghij0123456789.pdf';

class _Harness {
  _Harness({
    AttachmentType type = AttachmentType.png,
    bool seedInvoice = true,
    bool fromInvoice = true,
  }) {
    final path = type == AttachmentType.pdf ? _pdfPath : _imagePath;
    if (seedInvoice) {
      invoices.seedApproved(
        ownerId: 'u1',
        vehicleId: 'v1',
        invoiceId: 'inv1',
        file: InvoiceFile(
          path: path,
          type: type,
          sizeBytes: 2048,
          name: type == AttachmentType.pdf ? 'garage-invoice.pdf' : null,
        ),
      );
      fileStore.files[path] = type == AttachmentType.pdf
          ? Uint8List.fromList('%PDF-1.4'.codeUnits)
          : testPngBytes;
    }
    maintenance.seed(
      'u1',
      MaintenanceRecord(
        id: 'inv1',
        vehicleId: 'v1',
        details: MaintenanceDetails(
          date: DateTime(2026, 12, 1),
          type: MaintenanceEventType.periodicService,
          costAgorot: 69030,
        ),
        source: fromInvoice
            ? MaintenanceSource.invoice
            : MaintenanceSource.manual,
        invoiceId: fromInvoice ? 'inv1' : null,
        createdAt: DateTime(2026, 12, 1),
      ),
    );
  }

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository(
    initial: [testVehicle(id: 'v1', createdAt: DateTime(2025))],
  );
  final reminders = FakeReminderRepository();
  late final maintenance = FakeMaintenanceRepository(reminders: reminders);
  late final invoices = FakeInvoiceRepository(maintenance: maintenance);
  final fileStore = FakeFileStore();
  final fileOpener = FakeFileOpener();
  late AppLocalizations l10n;

  Future<void> openDetails(
    WidgetTester tester, {
    Locale locale = _en,
    bool withFiles = true,
    Size size = PhoneSizes.large,
    double textScale = 1,
  }) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    l10n = await l10nFor(locale);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: locale,
      size: size,
      textScale: textScale,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        fileStore: fileStore,
        withFileStore: withFiles,
        maintenance: maintenance,
        reminders: reminders,
        fileOpener: fileOpener,
        invoices: invoices,
      ),
    );
    await openFromNav(tester, 'myCar.maintenance');
    await _tap(tester, find.byKey(const Key('maintenance.record.inv1')));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _showInvoice(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('maintenance.invoice')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('MNT US03 AC4: a record from an invoice shows the original '
      'invoice photo, and opens it full screen with zoom', (tester) async {
    final h = _Harness();
    final semantics = tester.ensureSemantics();
    await h.openDetails(tester);
    await _showInvoice(tester);

    expect(find.text(h.l10n.maintenanceInvoiceLinked), findsOneWidget);
    expect(find.text(h.l10n.maintenanceInvoiceOriginal), findsOneWidget);
    expect(find.byKey(const Key('invoice.original.image')), findsOneWidget);
    expect(find.bySemanticsLabel(h.l10n.invoiceOriginalImage), findsOneWidget);
    expect(h.invoices.linkedFileCalls, 1);

    await _tap(tester, find.byKey(const Key('invoice.original.view')));
    expect(find.byType(InvoiceImageViewerScreen), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text(h.l10n.invoiceViewerZoomHint), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InvoiceImageViewerScreen), findsNothing);
    expect(find.byKey(const Key('maintenance.invoice')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('tapping the invoice photo also opens it full screen', (
    tester,
  ) async {
    final h = _Harness();
    await h.openDetails(tester);
    await _showInvoice(tester);

    await _tap(tester, find.byKey(const Key('invoice.original.image')));
    expect(find.byType(InvoiceImageViewerScreen), findsOneWidget);
  });

  testWidgets('a PDF invoice is shown as a document and opens in a viewer '
      'app after a private download', (tester) async {
    final h = _Harness(type: AttachmentType.pdf);
    await h.openDetails(tester);
    await _showInvoice(tester);

    expect(find.byKey(const Key('invoice.original.document')), findsOneWidget);
    expect(find.text('garage-invoice.pdf'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('attachment.open')));
    expect(h.fileOpener.opened, [AttachmentType.pdf]);
  });

  testWidgets('an invoice that no longer exists or is not linked is '
      'reported, with an icon and text', (tester) async {
    final h = _Harness(seedInvoice: false);
    await h.openDetails(tester);
    await _showInvoice(tester);

    expect(find.byKey(const Key('invoice.original.missing')), findsOneWidget);
    expect(find.text(h.l10n.invoiceOriginalMissing), findsOneWidget);
    expect(find.byIcon(Icons.link_off), findsOneWidget);
    expect(find.byKey(const Key('invoice.original.retry')), findsNothing);
  });

  testWidgets('a failed read is reported and can be retried', (tester) async {
    final h = _Harness();
    h.invoices.linkedFileFailure = DataFailure.network;
    await h.openDetails(tester);
    await _showInvoice(tester);

    expect(find.byKey(const Key('invoice.original.error')), findsOneWidget);
    expect(find.byKey(const Key('invoice.original.image')), findsNothing);

    h.invoices.linkedFileFailure = null;
    await _tap(tester, find.byKey(const Key('invoice.original.retry')));
    expect(find.byKey(const Key('invoice.original.error')), findsNothing);
    expect(find.byKey(const Key('invoice.original.image')), findsOneWidget);
    expect(h.invoices.linkedFileCalls, 2);
  });

  testWidgets('a failed file download is reported and can be retried', (
    tester,
  ) async {
    final h = _Harness();
    h.fileStore.downloadFailure = DataFailure.network;
    await h.openDetails(tester);
    await _showInvoice(tester);

    expect(find.byKey(const Key('invoice.original.error')), findsOneWidget);
    expect(find.byKey(const Key('invoice.original.view')), findsNothing);

    h.fileStore.downloadFailure = null;
    await _tap(tester, find.byKey(const Key('invoice.original.retry')));
    expect(find.byKey(const Key('invoice.original.view')), findsOneWidget);
  });

  testWidgets('without file storage nothing is read and a message explains '
      'why', (tester) async {
    final h = _Harness();
    await h.openDetails(tester, withFiles: false);
    await _showInvoice(tester);

    expect(
      find.byKey(const Key('invoice.original.unavailable')),
      findsOneWidget,
    );
    expect(h.invoices.linkedFileCalls, 0);
  });

  testWidgets('a manual record has no invoice section', (tester) async {
    final h = _Harness(fromInvoice: false);
    await h.openDetails(tester);

    expect(find.byKey(const Key('maintenance.invoice')), findsNothing);
    expect(find.text(h.l10n.maintenanceInvoiceOriginal), findsNothing);
    expect(h.invoices.linkedFileCalls, 0);
  });

  testWidgets('NFR-17: Hebrew, RTL, small phone and 2× text, accessibility '
      'guidelines', (tester) async {
    final h = _Harness();
    final semantics = tester.ensureSemantics();
    await h.openDetails(
      tester,
      locale: _he,
      size: PhoneSizes.small,
      textScale: 2,
    );
    await _showInvoice(tester);

    expect(find.text(h.l10n.maintenanceInvoiceOriginal), findsOneWidget);
    expect(find.text(h.l10n.invoiceViewOriginal), findsOneWidget);
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('maintenance.invoice'))),
      ),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    await _tap(tester, find.byKey(const Key('invoice.original.view')));
    expect(find.text(h.l10n.invoiceViewerZoomHint), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

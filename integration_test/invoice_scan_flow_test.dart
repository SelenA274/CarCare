// End-to-end test of Invoice Scanning against LOCAL Firebase emulators,
// with the real Firestore repositories and rules. The AI service is a fake
// (there is no emulator for Firebase AI Logic) and files are kept in
// memory (Supabase is not part of the local setup). Nothing is sent to a
// real project or AI service.
//
// Run against the ISOLATED emulator instance, like the other device tests
// (it deletes all emulator data; installs, then uninstalls the app):
//   firebase emulators:exec --config firebase.isolated.json \
//     --project carcare-f449a --only auth,firestore \
//     "flutter test integration_test/invoice_scan_flow_test.dart -d <android-emulator-id>"
//
// Traceability: MNT US03 AC4 (original invoice from the record),
// INV-AC-04/06/07 (record linked to the invoice, consent
// stored once), INV-FR-06 (one write for record and approval), INV-AC-03.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/features/account/data/firestore_user_settings_repository.dart';
import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/app/app.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/invoices/application/invoice_scan_controller.dart';
import 'package:car_care/features/invoices/data/ai_invoice_extractor.dart';
import 'package:car_care/features/invoices/data/firestore_invoice_repository.dart';
import 'package:car_care/features/invoices/presentation/linked_invoice_view.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/fake_files.dart';
import '../test/helpers/fake_invoices.dart';
import '../test/helpers/navigation.dart';

const String _host = '10.0.2.2';
const String _projectId = 'carcare-f449a';
const int _authPort = 9199;
const int _firestorePort = 8180;

Future<void> _resetEmulators() async {
  final client = HttpClient();
  try {
    for (final url in [
      'http://$_host:$_authPort/emulator/v1/projects/$_projectId/accounts',
      'http://$_host:$_firestorePort/emulator/v1/projects/$_projectId/databases/(default)/documents',
    ]) {
      final response = await (await client.deleteUrl(Uri.parse(url))).close();
      await response.transform(utf8.decoder).join();
      expect(response.statusCode, 200, reason: url);
    }
  } finally {
    client.close();
  }
}

Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 20),
);

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(tester);
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
  });

  testWidgets('scan, consent, review and confirm create one record "from '
      'invoice" and approve the invoice', (tester) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = (await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: 'invoice.tester@example.com',
      password: 'secret123',
    )).user!.uid;
    final vehicles = FirestoreVehicleRepository(fileStore: null);
    final vehicleId = vehicles.newVehicleId(uid);
    await vehicles.saveNewVehicle(
      ownerId: uid,
      vehicleId: vehicleId,
      details: const VehicleDetails(
        make: 'Hyundai',
        model: 'Tucson',
        year: 2021,
        vehicleType: VehicleType.petrol,
      ),
    );

    final files = FakeFileStore();
    final picker = FakeAttachmentPicker()..result = testPngAttachment();
    final date = CalendarDate.format(
      CalendarDate.today().subtract(const Duration(days: 2)),
    );
    final ai = FakeAiService(
      response: jsonEncode({
        'date': date,
        'type': 'repair',
        'description': 'Brake pads replaced',
        'totalCost': 1250.5,
        'currency': 'ILS',
      }),
    );
    final invoiceRepository = FirestoreInvoiceRepository();
    await tester.pumpWidget(
      CarCareApp(
        locale: const Locale('en'),
        authRepository: FirebaseAuthRepository(),
        garageServices: GarageServices(
          repository: vehicles,
          fileStore: files,
          picker: picker,
          maintenance: FirestoreMaintenanceRepository(fileStore: files),
          reminders: FirestoreReminderRepository(),
          fuel: FirestoreFuelRepository(),
          charging: FirestoreChargingRepository(),
          settings: FirestoreUserSettingsRepository(),
          expenses: FirestoreExpenseRepository(),
          fileOpener: DeviceFileOpener(),
          garageFinder: GarageFinderServices(
            directory: AssetGarageDirectorySource(),
            location: const GeolocatorDeviceLocation(),
            links: const DeviceLinkOpener(),
          ),
          stationFinder: StationFinderServices(
            directory: AssetStationDirectorySource(),
            location: const GeolocatorDeviceLocation(),
            links: const DeviceLinkOpener(),
          ),
          invoices: invoiceRepository,
          invoiceScanning: InvoiceScanServices(
            invoices: invoiceRepository,
            consent: FirestoreAiConsentRepository(),
            extractor: AiInvoiceExtractor(ai),
          ),
        ),
      ),
    );
    await settle(tester);

    await openFromNav(tester, 'add.scanInvoice');
    await tapAndSettle(tester, find.byKey(const Key('invoice.chooseFile')));
    expect(find.byKey(const Key('invoice.privacyNotice')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('invoice.consentAgree')));
    expect(find.byKey(const Key('invoice.confirmSave')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('invoice.confirmSave')));
    expect(find.byKey(const Key('invoice.saved')), findsOneWidget);

    final db = FirebaseFirestore.instance;
    final base = 'users/$uid/vehicles/$vehicleId';
    final invoices = (await db.collection('$base/invoices').get()).docs;
    expect(invoices, hasLength(1));
    final invoice = invoices.single;
    expect(invoice.data()['status'], 'approved');
    expect(invoice.data()['maintenanceRecordId'], invoice.id);
    expect(files.files.keys.single, invoice.data()['filePath']);

    final records = (await db.collection('$base/maintenance').get()).docs;
    expect(records, hasLength(1));
    final record = records.single;
    expect(record.id, invoice.id);
    expect(record.data()['source'], 'invoice');
    expect(record.data()['invoiceId'], invoice.id);
    expect(record.data()['type'], 'repair');
    expect(record.data()['date'], date);
    expect(record.data()['costAgorot'], 125050);

    final account = (await db.doc('users/$uid').get()).data()!;
    expect(account['invoiceAiConsent'], isTrue);
    expect(account['invoiceAiConsentAt'], isA<Timestamp>());

    // INV-AC-07: a second scan skips the notice; leaving it creates no
    // record and rejects that invoice (INV-AC-03).
    await openFromNav(tester, 'add.scanInvoice');
    await tapAndSettle(tester, find.byKey(const Key('invoice.chooseFile')));
    expect(find.byKey(const Key('invoice.privacyNotice')), findsNothing);
    await tapAndSettle(tester, find.byKey(const Key('invoice.cancel')));
    await tester.pump(const Duration(seconds: 2));
    final statuses = [
      for (final d in (await db.collection('$base/invoices').get()).docs)
        d.data()['status'],
    ]..sort();
    expect(statuses, ['approved', 'rejected']);
    expect((await db.collection('$base/maintenance').get()).docs, hasLength(1));
    expect(ai.requests, hasLength(2));

    // MNT US03 AC4: the record shows the original invoice, read through the
    // owner-only rules and downloaded privately.
    await openFromNav(tester, 'myCar.maintenance');
    await tapAndSettle(
      tester,
      find.byKey(Key('maintenance.record.${record.id}')),
    );
    await tester.ensureVisible(find.byKey(const Key('maintenance.invoice')));
    await settle(tester);
    expect(find.byKey(const Key('invoice.original.image')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('invoice.original.view')));
    expect(find.byType(InvoiceImageViewerScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);

    // A rejected invoice is never offered as a record's original.
    final rejected = (await db.collection('$base/invoices').get()).docs
        .singleWhere((d) => d.data()['status'] == 'rejected');
    await expectLater(
      invoiceRepository.linkedFile(
        ownerId: uid,
        vehicleId: vehicleId,
        invoiceId: rejected.id,
        recordId: rejected.id,
      ),
      throwsA(
        isA<DataException>().having(
          (e) => e.failure,
          'failure',
          DataFailure.notFound,
        ),
      ),
    );

    await FirebaseAuth.instance.signOut();
    await settle(tester);
  });
}

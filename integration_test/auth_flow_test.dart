// End-to-end authentication tests against the Firebase Authentication
// Emulator (decision D6). No real accounts are created and production data
// is never touched.
//
// Run (see docs/architecture/account-and-settings.md; history in
// docs/archive/phase1.md). The dashboard reads vehicles after sign-in, so
// Firestore is pointed at its emulator too and never at the real database:
// Run against the ISOLATED emulator instance (separate ports; it is
// started and stopped by the command, and the manual-testing emulator on
// 9099/8080 is never touched). Note: `flutter test integration_test`
// installs the app on the device, replacing an installed copy, and
// uninstalls it afterwards.
//   firebase emulators:exec --config firebase.isolated.json \
//     --project carcare-f449a --only auth,firestore \
//     "flutter test integration_test -d <android-emulator-id>"
//
// Traceability: PRD FR-001 / US-01 AC-1, AC-2; FR-002 / AC-3;
// FR-003 / AC-4; §4; Milestone 1 exit condition.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/features/account/data/firestore_user_settings_repository.dart';
import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/app/app.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_screen.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 10.0.2.2 is the host machine as seen from the Android emulator.
const String _host = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const String _projectId = 'carcare-f449a';

/// Ports of the ISOLATED emulator instance (firebase.isolated.json). These
/// tests delete all emulator accounts and data, so they never use the
/// emulator for manual testing (9099/8080).
const int _authPort = int.fromEnvironment(
  'AUTH_EMULATOR_PORT',
  defaultValue: 9199,
);
const int _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8180,
);

const _email = 'phase1.tester@example.com';
const _password = 'secret123';

/// Calls the emulator's REST API (test setup only).
Future<Map<String, dynamic>> _emulator(String method, String path) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse(
        'http://$_host:$_authPort/emulator/v1/projects/$_projectId/$path',
      ),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return body.isEmpty ? {} : jsonDecode(body) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}

/// Emails for which the emulator has generated a password-reset link.
Future<List<String>> _passwordResetEmails() async {
  final codes = (await _emulator('GET', 'oobCodes'))['oobCodes'] as List? ?? [];
  return [
    for (final c in codes.cast<Map<String, dynamic>>())
      if (c['requestType'] == 'PASSWORD_RESET') c['email'] as String,
  ];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations he;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    he = await AppLocalizations.delegate.load(const Locale('he'));
  });

  /// Clean state for each test: no session, no emulator accounts.
  Future<void> resetState({bool keepAccounts = false}) async {
    await FirebaseAuth.instance.signOut();
    if (!keepAccounts) await _emulator('DELETE', 'accounts');
  }

  Future<void> startApp(WidgetTester tester) async {
    await tester.pumpWidget(
      CarCareApp(
        authRepository: FirebaseAuthRepository(),
        garageServices: GarageServices(
          repository: FirestoreVehicleRepository(fileStore: null),
          fileStore: null,
          picker: DeviceAttachmentPicker(),
          maintenance: FirestoreMaintenanceRepository(fileStore: null),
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
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(
    WidgetTester tester, {
    required bool register,
    required String email,
    required String password,
  }) async {
    if (register) {
      await tester.tap(find.byKey(const Key('auth.switchMode')));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byKey(const Key('auth.email')), email);
    await tester.enterText(find.byKey(const Key('auth.password')), password);
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 20),
    );
  }

  testWidgets(
    'AC-1: registration creates an account and opens the empty SCR-02',
    (tester) async {
      await resetState();
      await startApp(tester);
      await submit(tester, register: true, email: _email, password: _password);

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(FirebaseAuth.instance.currentUser?.email, _email);
    },
  );

  testWidgets(
    'AC-2: duplicate email is rejected and no second account exists',
    (tester) async {
      await resetState(keepAccounts: true);
      await startApp(tester);
      await submit(tester, register: true, email: _email, password: _password);

      expect(find.text(he.errorEmailAlreadyInUse), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      expect(FirebaseAuth.instance.currentUser, isNull);
    },
  );

  testWidgets(
    'AC-2: a too-short password is rejected by the server policy too',
    (tester) async {
      await resetState(keepAccounts: true);
      // Bypass client validation to prove server-side enforcement (D5).
      await expectLater(
        FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: 'short@example.com',
          password: '12345',
        ),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'weak-password',
          ),
        ),
      );
    },
  );

  testWidgets(
    'AC-3: wrong password and unknown account show the same message',
    (tester) async {
      await resetState(keepAccounts: true);
      await startApp(tester);

      await submit(
        tester,
        register: false,
        email: _email,
        password: 'wrong-password',
      );
      expect(find.text(he.errorInvalidCredentials), findsOneWidget);

      await submit(
        tester,
        register: false,
        email: 'nobody@example.com',
        password: 'wrong-password',
      );
      expect(find.text(he.errorInvalidCredentials), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
    },
  );

  testWidgets('Milestone 1 exit: an existing user signs in', (tester) async {
    await resetState(keepAccounts: true);
    await startApp(tester);
    await submit(tester, register: false, email: _email, password: _password);

    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('AC-4: reset shows the same neutral confirmation for known and '
      'unknown emails, and only the known one gets a link', (tester) async {
    await resetState(keepAccounts: true);
    await startApp(tester);

    for (final email in [_email, 'nobody@example.com']) {
      await tester.enterText(find.byKey(const Key('auth.email')), email);
      await tester.tap(find.byKey(const Key('auth.forgotPassword')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reset.send')));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20),
      );
      expect(find.text(he.resetConfirmation), findsOneWidget, reason: email);
      await tester.tap(find.byKey(const Key('reset.backToSignIn')));
      await tester.pumpAndSettle();
    }

    final sentTo = await _passwordResetEmails();
    expect(sentTo, contains(_email));
    expect(sentTo, isNot(contains('nobody@example.com')));
  });
}

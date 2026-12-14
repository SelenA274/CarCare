import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/appearance/theme_preference.dart';
import 'app/environment/app_environment.dart';
import 'app/environment/environment_guard.dart';
import 'app/environment/environment_widgets.dart';
import 'app/environment/environments.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/expenses/data/firestore_expense_repository.dart';
import 'features/fuel/data/firestore_fuel_repository.dart';
import 'features/maintenance/data/firestore_maintenance_repository.dart';
import 'features/vehicles/application/garage_services.dart';
import 'features/vehicles/data/firestore_vehicle_repository.dart';
import 'shared/files/attachment_picker.dart';
import 'shared/files/file_opener.dart';
import 'shared/files/file_store.dart';
import 'shared/files/supabase_file_store.dart';

// The environment (QA or production) is chosen by the build flavor only:
//   flutter run --flavor qa      QA: test projects, synthetic data
//   flutter run --flavor prod    production: carcare-f449a
// See docs/environments.md. All project identifiers are in
// lib/app/environment/environments.dart.
//
// Development-only switches (debug builds of QA only; refused otherwise):
// --dart-define=USE_AUTH_EMULATOR=true        local Firebase Auth Emulator
// --dart-define=USE_FIRESTORE_EMULATOR=true   local Firestore Emulator (8080)
// --dart-define=AUTH_EMULATOR_HOST=...        default 10.0.2.2 (Android
//                                             emulator), Auth port 9099
// --dart-define=CARCARE_LOCALE=en             preview the English interface
const bool _useAuthEmulator = bool.fromEnvironment('USE_AUTH_EMULATOR');
const bool _useFirestoreEmulator = bool.fromEnvironment(
  'USE_FIRESTORE_EMULATOR',
);
const String _emulatorHost = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const String _devLocale = String.fromEnvironment('CARCARE_LOCALE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final EnvironmentConfig config;
  try {
    config = await _startBackend();
  } on EnvironmentException catch (e) {
    _log('[CarCare][env] Refusing to start: $e');
    runApp(ConfigurationErrorApp(details: e.toString()));
    return;
  }

  final storage = config.fileStorage;
  final FileStore? fileStore = storage == null
      ? null
      : SupabaseFileStore(
          config: storage,
          // Firebase ID token of the signed-in user (refreshed when needed).
          accessToken: () async =>
              FirebaseAuth.instance.currentUser?.getIdToken(),
        );
  _log(
    '[CarCare][env] ${config.label} (${config.environment.name}) · '
    'Firebase project ${config.expectedFirebaseProjectId} · '
    'auth ${_useAuthEmulator ? 'LOCAL emulator' : 'server'} · '
    'data ${_useFirestoreEmulator ? 'LOCAL emulator' : 'server'} · '
    'files ${fileStore == null ? 'NOT configured (photos unavailable)' : 'configured'}',
  );

  final locale = kDebugMode && _devLocale.isNotEmpty
      ? Locale(_devLocale)
      : CarCareApp.defaultLocale;

  final Widget app = CarCareApp(
    authRepository: FirebaseAuthRepository(),
    garageServices: GarageServices(
      repository: FirestoreVehicleRepository(fileStore: fileStore),
      fileStore: fileStore,
      picker: DeviceAttachmentPicker(),
      maintenance: FirestoreMaintenanceRepository(fileStore: fileStore),
      reminders: FirestoreNextServiceReminderRepository(),
      fuel: FirestoreFuelRepository(),
      expenses: FirestoreExpenseRepository(),
      fileOpener: DeviceFileOpener(),
    ),
    locale: locale,
    // Loaded before the first frame, so the saved appearance is applied
    // without a flash of the wrong theme.
    themeController: ThemeController(await _themePreferenceStore()),
  );
  runApp(
    config.isProduction
        ? app
        : EnvironmentBanner(label: config.label, child: app),
  );
}

/// Selects the environment, checks it, and connects Firebase. Throws
/// [EnvironmentException] before anything is contacted if the
/// configuration is missing or would mix environments.
Future<EnvironmentConfig> _startBackend() async {
  final environment = environmentForFlavor(
    appFlavor,
    isIOS: defaultTargetPlatform == TargetPlatform.iOS,
  );
  final config = environment == AppEnvironment.production
      ? productionEnvironment
      : qaEnvironment;
  final emulatorsRequested = _useAuthEmulator || _useFirestoreEmulator;

  final FirebaseOptions options;
  try {
    options = config.firebaseOptions();
  } on UnsupportedError {
    throw const EnvironmentException([
      EnvironmentProblem.firebaseNotConfigured,
    ]);
  }
  // Before connecting: the options must belong to this environment.
  ensureEnvironment(
    config,
    firebaseProjectId: options.projectId,
    emulatorsRequested: emulatorsRequested,
    productionIdentifiers: productionIdentifiers,
  );
  if (emulatorsRequested && !kDebugMode) {
    throw const EnvironmentException([EnvironmentProblem.emulatorsNotAllowed]);
  }

  await Firebase.initializeApp(options: options);
  // After connecting: the initialized app (which on Android also reflects
  // the flavor's google-services.json) must name the same project.
  ensureEnvironment(
    config,
    firebaseProjectId: Firebase.app().options.projectId,
    emulatorsRequested: emulatorsRequested,
    productionIdentifiers: productionIdentifiers,
  );

  if (_useAuthEmulator) {
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
  }
  // No offline mode (GAR §3.3): nothing is cached on disk, so data is never
  // shown as saved before the server confirmed it, and no vehicle data
  // stays on the device after sign-out.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
  if (_useFirestoreEmulator) {
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
  }
  return config;
}

/// Debug builds only; never logs secrets.
void _log(String message) {
  if (kDebugMode) debugPrint(message);
}

/// Persistent store for the appearance choice; falls back to a
/// non-persistent store if device storage is unavailable.
Future<ThemePreferenceStore> _themePreferenceStore() async {
  try {
    return SharedPreferencesThemePreferenceStore(
      await SharedPreferences.getInstance(),
    );
  } catch (_) {
    return InMemoryThemePreferenceStore();
  }
}

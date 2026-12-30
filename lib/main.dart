import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/appearance/language_preference.dart';
import 'app/appearance/theme_preference.dart';
import 'app/environment/app_environment.dart';
import 'app/environment/environment_guard.dart';
import 'app/environment/environment_widgets.dart';
import 'app/environment/environments.dart';
import 'features/account/data/firestore_user_record_store.dart';
import 'features/account/data/firestore_user_settings_repository.dart';
import 'features/assistant/data/ai_car_assistant.dart';
import 'features/assistant/data/simulated_assistant.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/expenses/data/firestore_expense_repository.dart';
import 'features/find_my_car/application/find_my_car_services.dart';
import 'features/find_my_car/data/firestore_parking_repository.dart';
import 'features/find_my_car/data/local_parking_reminder_markers.dart';
import 'features/fuel/data/firestore_charging_repository.dart';
import 'features/fuel/data/firestore_fuel_repository.dart';
import 'features/garage_finder/application/garage_finder_controller.dart';
import 'features/garage_finder/data/asset_garage_directory_source.dart';
import 'features/invoices/application/invoice_scan_controller.dart';
import 'features/invoices/data/ai_invoice_extractor.dart';
import 'features/invoices/data/firestore_invoice_repository.dart';
import 'features/maintenance/data/firestore_maintenance_repository.dart';
import 'features/reminders/data/firestore_reminder_repository.dart';
import 'features/reminders/data/local_reminder_notifier.dart';
import 'features/station_finder/application/station_finder_controller.dart';
import 'features/station_finder/data/asset_station_directory_source.dart';
import 'features/vehicles/application/garage_services.dart';
import 'features/vehicles/data/firestore_vehicle_repository.dart';
import 'shared/ai/ai_service.dart';
import 'shared/ai/firebase_ai_service.dart';
import 'shared/ai/guarded_ai_service.dart';
import 'shared/ai/simulated_ai_service.dart';
import 'shared/files/attachment_picker.dart';
import 'shared/files/device_file_store.dart';
import 'shared/files/file_opener.dart';
import 'shared/files/file_store.dart';
import 'shared/files/supabase_file_store.dart';
import 'shared/links/link_opener.dart';
import 'shared/location/device_location.dart';

// One shared environment: Firebase project carcare-f449a (`flutter run`).
// See docs/architecture/environments.md. All project identifiers are in
// lib/app/environment/environments.dart.
//
// Optional development-only switches (debug builds only; a release build
// that sets any of them refuses to start):
// --dart-define=USE_AUTH_EMULATOR=true        local Firebase Auth Emulator
// --dart-define=USE_FIRESTORE_EMULATOR=true   local Firestore Emulator (8080)
// --dart-define=AUTH_EMULATOR_HOST=...        default 10.0.2.2 (Android
//                                             emulator), Auth port 9099
// --dart-define=USE_AI_SIMULATOR=true         simulated AI answers (there is
//                                             no emulator for Firebase AI
//                                             Logic); nothing is sent
// --dart-define=USE_DEVICE_FILE_STORE=true    files in the app's private
//                                             folder instead of the file
//                                             service (while none is set)
// --dart-define=APP_CHECK_DEBUG_TOKEN=...     App Check debug token registered
//                                             in the Firebase console;
//                                             kept in a git-ignored file and
//                                             passed with
//                                             --dart-define-from-file
// --dart-define=CARCARE_LOCALE=en             preview the English interface
const bool _useAuthEmulator = bool.fromEnvironment('USE_AUTH_EMULATOR');
const bool _useFirestoreEmulator = bool.fromEnvironment(
  'USE_FIRESTORE_EMULATOR',
);
const String _emulatorHost = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const bool _useAiSimulator = bool.fromEnvironment('USE_AI_SIMULATOR');
const bool _useDeviceFiles = bool.fromEnvironment('USE_DEVICE_FILE_STORE');
const String _appCheckDebugToken = String.fromEnvironment(
  'APP_CHECK_DEBUG_TOKEN',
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
  final FileStore? fileStore = _useDeviceFiles
      ? DeviceFileStore(
          Directory(
            '${(await getApplicationSupportDirectory()).path}/local_files',
          ),
        )
      : storage == null
      ? null
      : SupabaseFileStore(
          config: storage,
          // Firebase ID token of the signed-in user (refreshed when needed).
          accessToken: () async =>
              FirebaseAuth.instance.currentUser?.getIdToken(),
        );
  final ai = await _aiService(config);
  _log(
    '[CarCare][env] ${config.label} · '
    'Firebase project ${config.expectedFirebaseProjectId} · '
    'auth ${_useAuthEmulator ? 'LOCAL emulator' : 'server'} · '
    'data ${_useFirestoreEmulator ? 'LOCAL emulator' : 'server'} · '
    'files ${_useDeviceFiles ? 'ON DEVICE (debug)' : (fileStore == null ? 'NOT configured (photos unavailable)' : 'configured')} · '
    'ai ${_useAiSimulator ? 'SIMULATED' : (ai == null ? 'NOT configured' : config.aiModel)}',
  );

  final locale = kDebugMode && _devLocale.isNotEmpty
      ? Locale(_devLocale)
      : CarCareApp.defaultLocale;

  // Reminder notifications (REM-FR-03). Prepares the plugin and the time
  // zone only: permission is asked in context, never at start (D6).
  final notifications = LocalReminderNotifier();
  await notifications.initialize();

  final invoices = FirestoreInvoiceRepository();
  final Widget app = CarCareApp(
    authRepository: FirebaseAuthRepository(),
    garageServices: GarageServices(
      repository: FirestoreVehicleRepository(fileStore: fileStore),
      fileStore: fileStore,
      picker: DeviceAttachmentPicker(),
      maintenance: FirestoreMaintenanceRepository(fileStore: fileStore),
      reminders: FirestoreReminderRepository(),
      fuel: FirestoreFuelRepository(),
      charging: FirestoreChargingRepository(),
      expenses: FirestoreExpenseRepository(),
      settings: FirestoreUserSettingsRepository(),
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
      invoices: invoices,
      assistant: ai == null ? null : AiCarAssistant(ai),
      notifications: notifications,
      userRecord: FirestoreUserRecordStore(),
      // Find My Car: the same Firebase project and Firestore settings as
      // every other repository; the location and links of Garage Finder.
      findMyCar: FindMyCarServices(
        repository: FirestoreParkingRepository(),
        markers: const LocalParkingReminderMarkers(),
      ),
      invoiceScanning: ai == null
          ? null
          : InvoiceScanServices(
              invoices: invoices,
              consent: FirestoreAiConsentRepository(),
              extractor: AiInvoiceExtractor(ai),
            ),
    ),
    locale: locale,
    // Loaded before the first frame, so the saved appearance is applied
    // without a flash of the wrong theme.
    themeController: ThemeController(await _themePreferenceStore()),
    // The language chosen with the language button, remembered across
    // restarts; Hebrew (or CARCARE_LOCALE in debug) until one is chosen.
    languageController: LanguageController(
      await _languagePreferenceStore(),
      initial: locale,
    ),
  );
  runApp(app);
}

/// Checks the environment and connects Firebase. Throws
/// [EnvironmentException] before anything is contacted if the
/// configuration is missing or inconsistent.
Future<EnvironmentConfig> _startBackend() async {
  final config = appEnvironment;
  // The AI simulator and the device file store replace a backend service
  // like the emulators do, so they follow the same rule (debug builds only).
  final emulatorsRequested =
      _useAuthEmulator ||
      _useFirestoreEmulator ||
      _useAiSimulator ||
      _useDeviceFiles;

  final FirebaseOptions options;
  try {
    options = config.firebaseOptions();
  } on UnsupportedError {
    throw const EnvironmentException([
      EnvironmentProblem.firebaseNotConfigured,
    ]);
  }
  // Before connecting: the options must belong to the expected project,
  // and emulators are refused outside debug builds.
  ensureEnvironment(
    config,
    firebaseProjectId: options.projectId,
    emulatorsRequested: emulatorsRequested,
    isDebugBuild: kDebugMode,
  );

  await Firebase.initializeApp(options: options);
  // After connecting: the initialized app (which on Android also reflects
  // android/app/google-services.json) must name the same project.
  ensureEnvironment(
    config,
    firebaseProjectId: Firebase.app().options.projectId,
    emulatorsRequested: emulatorsRequested,
    isDebugBuild: kDebugMode,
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

/// The AI service of this run, with the shared timeout and call limit, or
/// `null` when AI is not set up for the environment (AI features are then
/// not offered).
///
/// The real service is Gemini through Firebase AI Logic, protected by
/// Firebase App Check (master PRD §11): debug builds use the App Check debug
/// provider (its token must be registered in the Firebase console), release
/// builds Play Integrity.
Future<AiService?> _aiService(EnvironmentConfig config) async {
  if (_useAiSimulator) {
    return GuardedAiService(
      SimulatedAiService({
        AiPurpose.invoiceExtraction: simulatedInvoiceResponse,
        AiPurpose.assistant: simulatedAssistantResponse,
        AiPurpose.historyAnalysis: simulatedAnalysisResponse,
      }),
    );
  }
  if (!config.hasAi) return null;
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider(
              debugToken: _appCheckDebugToken.isEmpty
                  ? null
                  : _appCheckDebugToken,
            )
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
    // Names the provider and where the debug token came from; never the
    // token itself. Without a token from the local configuration, the SDK
    // generates one and prints it to logcat (tag DebugAppCheckProvider).
    _log(
      '[CarCare][env] App Check active · '
      '${kDebugMode ? 'debug provider, token ${_appCheckDebugToken.isEmpty ? 'generated by the SDK (see logcat)' : 'from local configuration'}' : 'Play Integrity'}',
    );
  } catch (e) {
    // AI requests are then rejected by the server and reported as "not
    // set up"; the rest of the app keeps working (NFR-08).
    _log('[CarCare][env] App Check not activated: ${e.runtimeType}');
  }
  return GuardedAiService(FirebaseAiService(modelName: config.aiModel));
}

/// Debug builds only; never logs secrets.
void _log(String message) {
  if (kDebugMode) debugPrint(message);
}

/// Persistent store for the language choice; falls back to a
/// non-persistent store if device storage is unavailable.
Future<LanguagePreferenceStore> _languagePreferenceStore() async {
  try {
    return SharedPreferencesLanguagePreferenceStore(
      await SharedPreferences.getInstance(),
    );
  } catch (_) {
    return InMemoryLanguagePreferenceStore();
  }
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

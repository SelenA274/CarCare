import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/appearance/theme_preference.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'firebase_options.dart';

// Development-only switches, passed with --dart-define. They are not product
// features and have no effect in release builds. See docs/phase1.md.
//
// --dart-define=USE_AUTH_EMULATOR=true   use the local Firebase Auth Emulator
//                                        instead of the real project (D2/D6)
// --dart-define=AUTH_EMULATOR_HOST=...   default 10.0.2.2 (Android emulator)
// --dart-define=CARCARE_LOCALE=en        preview the English interface (D3)
const bool _useAuthEmulator = bool.fromEnvironment('USE_AUTH_EMULATOR');
const String _authEmulatorHost = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const String _devLocale = String.fromEnvironment('CARCARE_LOCALE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (kDebugMode && _useAuthEmulator) {
    await FirebaseAuth.instance.useAuthEmulator(_authEmulatorHost, 9099);
  }
  if (kDebugMode) {
    // Makes the backend of a debug build visible in logcat: a build made
    // with USE_AUTH_EMULATOR=true fails every auth request (generic error)
    // when the local emulator is not running.
    debugPrint(
      _useAuthEmulator
          ? '[CarCare][auth] Using the LOCAL Auth Emulator at '
                '$_authEmulatorHost:9099 (start it with '
                '"firebase emulators:start --only auth").'
          : '[CarCare][auth] Using the REAL Firebase project '
                '${DefaultFirebaseOptions.currentPlatform.projectId}.',
    );
  }

  final locale = kDebugMode && _devLocale.isNotEmpty
      ? Locale(_devLocale)
      : CarCareApp.defaultLocale;

  runApp(
    CarCareApp(
      authRepository: FirebaseAuthRepository(),
      locale: locale,
      // Loaded before the first frame, so the saved appearance is applied
      // without a flash of the wrong theme.
      themeController: ThemeController(await _themePreferenceStore()),
    ),
  );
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

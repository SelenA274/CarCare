// Opt-in smoke test of the REAL Gemini path: Firebase AI Logic in
// carcare-f449a, protected by App Check (debug provider). Unlike the other
// device tests it does contact the real project: it sends ONE fixed,
// synthetic text request (no user, vehicle or invoice data) and counts
// against the free-tier quota. It reads and writes no Firestore data.
//
// Needs the App Check debug token registered in the Firebase console and
// kept in the git-ignored config/dev.local.json (docs/architecture/environments.md):
//   flutter test integration_test/gemini_smoke_test.dart -d <android-emulator-id> \
//     --dart-define-from-file=config/dev.local.json
//
// Prints the outcome (failure type only, never content or the token).
import 'package:car_care/app/environment/environments.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/ai/firebase_ai_service.dart';
import 'package:car_care/shared/ai/guarded_ai_service.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const String _appCheckDebugToken = String.fromEnvironment(
  'APP_CHECK_DEBUG_TOKEN',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a real Gemini request succeeds through App Check', (_) async {
    expect(
      _appCheckDebugToken,
      isNotEmpty,
      reason: 'pass --dart-define-from-file=config/dev.local.json',
    );
    expect(appEnvironment.hasAi, isTrue, reason: 'aiModel is not set');

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    expect(Firebase.app().options.projectId, firebaseProjectId);
    // The same activation as lib/main.dart in a debug build.
    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(debugToken: _appCheckDebugToken),
    );

    final ai = GuardedAiService(
      FirebaseAiService(modelName: appEnvironment.aiModel),
    );
    final AiResponse response;
    try {
      response = await ai.generate(
        AiRequest(
          purpose: AiPurpose.assistant,
          turns: [AiTurn.user('Reply with the single word OK.')],
          temperature: 0,
        ),
      );
    } on AiException catch (e) {
      // ignore: avoid_print
      print('[gemini-smoke] FAILED: ${e.failure.name}');
      rethrow;
    }
    // ignore: avoid_print
    print(
      '[gemini-smoke] OK · model ${appEnvironment.aiModel} · '
      '${response.text.trim().length} characters',
    );
    expect(response.text.trim(), isNotEmpty);
  });
}

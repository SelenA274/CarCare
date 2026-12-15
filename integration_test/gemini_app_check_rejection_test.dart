// Opt-in check that Firebase AI Logic in carcare-f449a REJECTS a request
// whose App Check token is not valid (App Check enforced), and how the app
// reports it. It activates App Check with a debug token that is NOT
// registered, so the token exchange fails and the request carries no valid
// App Check token. One request; no Firestore or Supabase data.
//
//   flutter test integration_test/gemini_app_check_rejection_test.dart \
//     -d <android-emulator-id>
//
// (No dart-define needed: the real debug token must NOT be used here.)
// Prints the SDK error type and the app's failure; never a token.
import 'package:car_care/app/environment/environments.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/ai/firebase_ai_service.dart';
import 'package:car_care/shared/ai/guarded_ai_service.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// A well-formed debug token that is not registered in the project.
const String _unregisteredToken = '00000000-0000-4000-8000-000000000000';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a request without a valid App Check token is rejected', (
    _,
  ) async {
    expect(appEnvironment.hasAi, isTrue, reason: 'aiModel is not set');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    expect(Firebase.app().options.projectId, firebaseProjectId);
    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(debugToken: _unregisteredToken),
    );

    // 1. What the SDK throws (type and a short, sanitised message).
    Object? raw;
    try {
      await FirebaseAI.googleAI()
          .generativeModel(model: appEnvironment.aiModel)
          .generateContent([Content.text('Reply with the single word OK.')]);
    } catch (e) {
      raw = e;
    }
    final message = raw is FirebaseAIException ? raw.message : '$raw';
    // ignore: avoid_print
    print(
      '[app-check-rejection] sdk: ${raw?.runtimeType ?? 'NO ERROR'} · '
      '${message.replaceAll(RegExp(r'key=[^&\s]+'), 'key=…').split('\n').first}',
    );
    expect(raw, isNotNull, reason: 'the request must be rejected');

    // 2. What the app's AI service reports for the same request.
    await Future<void>.delayed(const Duration(seconds: 3));
    AiFailure? failure;
    try {
      await GuardedAiService(
        FirebaseAiService(modelName: appEnvironment.aiModel),
      ).generate(
        AiRequest(
          purpose: AiPurpose.invoiceExtraction,
          turns: [AiTurn.user('Reply with the single word OK.')],
          temperature: 0,
        ),
      );
    } on AiException catch (e) {
      failure = e.failure;
    }
    // ignore: avoid_print
    print('[app-check-rejection] app failure: ${failure?.name ?? 'NONE'}');
    expect(failure, isNotNull, reason: 'never shown as a success');
  });
}

// The single environment definition and the startup guard
// (docs/architecture/environments.md).
import 'package:car_care/app/environment/app_environment.dart';
import 'package:car_care/app/environment/environment_guard.dart';
import 'package:car_care/app/environment/environment_widgets.dart';
import 'package:car_care/app/environment/environments.dart';
import 'package:car_care/shared/files/supabase_file_store.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _options = FirebaseOptions(
  apiKey: 'k',
  appId: 'a',
  messagingSenderId: 'm',
  projectId: 'carcare-f449a',
);

EnvironmentConfig _config({
  String expected = 'carcare-f449a',
  String? storageUrl = 'https://ref.supabase.co',
}) => EnvironmentConfig(
  label: 'CarCare',
  firebaseOptions: () => _options,
  expectedFirebaseProjectId: expected,
  fileStorage: storageUrl == null
      ? null
      : SupabaseStorageConfig(url: storageUrl),
);

List<EnvironmentProblem> _check(
  EnvironmentConfig config, {
  String projectId = 'carcare-f449a',
  bool emulators = false,
  bool debug = true,
}) => checkEnvironment(
  config,
  firebaseProjectId: projectId,
  emulatorsRequested: emulators,
  isDebugBuild: debug,
);

void main() {
  group('the real configuration', () {
    test('targets carcare-f449a, with matching Firebase options', () {
      expect(firebaseProjectId, 'carcare-f449a');
      expect(appEnvironment.expectedFirebaseProjectId, 'carcare-f449a');
      // Android options (the test host platform is not iOS/Android).
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        expect(appEnvironment.firebaseOptions().projectId, 'carcare-f449a');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('passes the guard in debug and release builds', () {
      for (final debug in [true, false]) {
        expect(_check(appEnvironment, debug: debug), isEmpty);
      }
    });

    test('file storage is unset or HTTPS', () {
      final url = appEnvironment.fileStorage?.url;
      if (supabaseUrl.isEmpty) {
        expect(url, isNull);
      } else {
        expect(url, startsWith('https://'));
      }
    });

    test('AI uses the default Gemini model', () {
      expect(defaultAiModel, isNotEmpty);
      expect(appEnvironment.aiModel, defaultAiModel);
      expect(appEnvironment.hasAi, isTrue);
    });
  });

  group('Firebase project validation', () {
    test('a consistent configuration passes', () {
      expect(_check(_config()), isEmpty);
      expect(_check(_config(storageUrl: null)), isEmpty);
    });

    test('a project that is not set up is refused', () {
      expect(_check(_config(expected: ''), projectId: 'anything'), [
        EnvironmentProblem.firebaseNotConfigured,
      ]);
    });

    test('options or native config of another project are refused', () {
      for (final other in ['carcare-qa-1xr3y', 'demo-x', '']) {
        expect(
          _check(_config(), projectId: other),
          [EnvironmentProblem.firebaseProjectMismatch],
          reason: other,
        );
      }
    });
  });

  group('emulator safety', () {
    test('emulators are allowed in debug builds', () {
      expect(_check(_config(), emulators: true), isEmpty);
    });

    test('emulators are refused in release builds', () {
      expect(_check(_config(), emulators: true, debug: false), [
        EnvironmentProblem.emulatorsNotAllowed,
      ]);
    });

    test('without emulators a release build is fine', () {
      expect(_check(_config(), debug: false), isEmpty);
    });
  });

  group('file storage HTTPS', () {
    test('a non-HTTPS file service is refused', () {
      for (final url in ['http://ref.supabase.co', 'ref.supabase.co', '']) {
        expect(
          _check(_config(storageUrl: url)),
          [EnvironmentProblem.insecureFileStorage],
          reason: url,
        );
      }
    });
  });

  test('ensureEnvironment throws with every problem', () {
    expect(
      () => ensureEnvironment(
        _config(storageUrl: 'http://x'),
        firebaseProjectId: 'other',
        emulatorsRequested: true,
        isDebugBuild: false,
      ),
      throwsA(
        isA<EnvironmentException>().having((e) => e.problems, 'problems', [
          EnvironmentProblem.firebaseProjectMismatch,
          EnvironmentProblem.emulatorsNotAllowed,
          EnvironmentProblem.insecureFileStorage,
        ]),
      ),
    );
  });

  testWidgets('a configuration error is shown, localized', (tester) async {
    await tester.pumpWidget(
      const ConfigurationErrorApp(details: 'EnvironmentException(x)'),
    );
    await tester.pumpAndSettle();
    expect(find.text('לא ניתן להפעיל את CarCare'), findsOneWidget);
    expect(find.byKey(const Key('configurationError.details')), findsOneWidget);
  });
}

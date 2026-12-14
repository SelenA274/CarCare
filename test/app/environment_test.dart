// Environment selection and the guard that keeps QA and production apart
// (docs/environments.md).
import 'package:car_care/app/environment/app_environment.dart';
import 'package:car_care/app/environment/environment_guard.dart';
import 'package:car_care/app/environment/environment_widgets.dart';
import 'package:car_care/app/environment/environments.dart';
import 'package:car_care/shared/files/supabase_file_store.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _options = FirebaseOptions(
  apiKey: 'k',
  appId: 'a',
  messagingSenderId: 'm',
  projectId: 'p',
);

EnvironmentConfig _config({
  AppEnvironment environment = AppEnvironment.qa,
  String expected = 'carcare-qa-123',
  String? storageUrl = 'https://qa-ref.supabase.co',
  bool allowsEmulators = true,
}) => EnvironmentConfig(
  environment: environment,
  label: 'TEST',
  firebaseOptions: () => _options,
  expectedFirebaseProjectId: expected,
  fileStorage: storageUrl == null
      ? null
      : SupabaseStorageConfig(url: storageUrl),
  allowsEmulators: allowsEmulators,
);

const _production = {'carcare-f449a', 'https://prod-ref.supabase.co'};

List<EnvironmentProblem> _check(
  EnvironmentConfig config, {
  String projectId = 'carcare-qa-123',
  bool emulators = false,
}) => checkEnvironment(
  config,
  firebaseProjectId: projectId,
  emulatorsRequested: emulators,
  productionIdentifiers: _production,
);

void main() {
  group('flavor selection', () {
    test('qa and prod select their environment', () {
      expect(environmentForFlavor('qa', isIOS: false), AppEnvironment.qa);
      expect(
        environmentForFlavor('prod', isIOS: false),
        AppEnvironment.production,
      );
    });

    test('no or an unknown flavor on Android is refused, never defaulted', () {
      for (final flavor in [null, '', 'test', 'production', 'QA']) {
        expect(
          () => environmentForFlavor(flavor, isIOS: false),
          throwsA(
            isA<EnvironmentException>().having((e) => e.problems, 'problems', [
              EnvironmentProblem.unknownFlavor,
            ]),
          ),
          reason: '$flavor',
        );
      }
    });

    test('iOS has only the production configuration', () {
      expect(
        environmentForFlavor(null, isIOS: true),
        AppEnvironment.production,
      );
      expect(environmentForFlavor('qa', isIOS: true), AppEnvironment.qa);
    });
  });

  group('guard', () {
    test('a consistent QA configuration passes', () {
      expect(_check(_config()), isEmpty);
      expect(_check(_config(), emulators: true), isEmpty);
      expect(_check(_config(storageUrl: null)), isEmpty);
    });

    test('a QA project that is not set up yet is refused', () {
      expect(_check(_config(expected: ''), projectId: 'anything'), [
        EnvironmentProblem.firebaseNotConfigured,
      ]);
    });

    test('options or native config of another project are refused', () {
      expect(_check(_config(), projectId: 'carcare-qa-999'), [
        EnvironmentProblem.firebaseProjectMismatch,
      ]);
    });

    test('QA can never use the production Firebase project', () {
      expect(
        _check(_config(), projectId: 'carcare-f449a'),
        containsAll([
          EnvironmentProblem.firebaseProjectMismatch,
          EnvironmentProblem.qaUsesProduction,
        ]),
      );
      expect(
        _check(_config(expected: 'carcare-f449a'), projectId: 'carcare-f449a'),
        [EnvironmentProblem.qaUsesProduction],
      );
    });

    test('QA can never use the production Supabase project', () {
      expect(_check(_config(storageUrl: 'https://prod-ref.supabase.co')), [
        EnvironmentProblem.qaUsesProduction,
      ]);
    });

    test('production may use its own identifiers, but never emulators', () {
      final production = _config(
        environment: AppEnvironment.production,
        expected: 'carcare-f449a',
        storageUrl: 'https://prod-ref.supabase.co',
        allowsEmulators: false,
      );
      expect(_check(production, projectId: 'carcare-f449a'), isEmpty);
      expect(_check(production, projectId: 'carcare-f449a', emulators: true), [
        EnvironmentProblem.emulatorsNotAllowed,
      ]);
    });

    test('the file service must use HTTPS', () {
      expect(_check(_config(storageUrl: 'http://qa-ref.supabase.co')), [
        EnvironmentProblem.insecureFileStorage,
      ]);
    });

    test('ensureEnvironment throws with every problem', () {
      expect(
        () => ensureEnvironment(
          _config(storageUrl: 'http://x'),
          firebaseProjectId: 'other',
          emulatorsRequested: false,
          productionIdentifiers: _production,
        ),
        throwsA(
          isA<EnvironmentException>().having((e) => e.problems, 'problems', [
            EnvironmentProblem.firebaseProjectMismatch,
            EnvironmentProblem.insecureFileStorage,
          ]),
        ),
      );
    });
  });

  group('the real definitions', () {
    test('production is carcare-f449a, without emulators', () {
      expect(productionEnvironment.environment, AppEnvironment.production);
      expect(productionEnvironment.expectedFirebaseProjectId, 'carcare-f449a');
      expect(productionEnvironment.allowsEmulators, isFalse);
      expect(
        productionEnvironment.firebaseOptions().projectId,
        'carcare-f449a',
      );
    });

    test('QA shares no identifier with production', () {
      expect(qaEnvironment.environment, AppEnvironment.qa);
      expect(
        productionIdentifiers,
        isNot(contains(qaEnvironment.expectedFirebaseProjectId)),
      );
      final qaStorage = qaEnvironment.fileStorage?.url;
      if (qaStorage != null) {
        expect(productionIdentifiers, isNot(contains(qaStorage)));
      }
    });

    test('QA refuses to start until its Firebase project is configured', () {
      // Until `flutterfire configure` replaces the placeholder and the QA
      // project id is set, the QA build stops with a configuration error.
      if (qaEnvironment.expectedFirebaseProjectId.isEmpty) {
        expect(
          () => qaEnvironment.firebaseOptions(),
          throwsA(isA<UnsupportedError>()),
        );
      } else {
        expect(
          qaEnvironment.firebaseOptions().projectId,
          qaEnvironment.expectedFirebaseProjectId,
        );
      }
    });
  });

  group('widgets', () {
    testWidgets('QA builds show a TEST ribbon', (tester) async {
      await tester.pumpWidget(
        const EnvironmentBanner(
          label: 'TEST',
          child: MaterialApp(home: Scaffold()),
        ),
      );
      expect(
        find.byWidgetPredicate((w) => w is Banner && w.message == 'TEST'),
        findsOneWidget,
      );
    });

    testWidgets('a configuration error is shown, localized', (tester) async {
      await tester.pumpWidget(
        const ConfigurationErrorApp(details: 'EnvironmentException(x)'),
      );
      await tester.pumpAndSettle();
      expect(find.text('לא ניתן להפעיל את CarCare'), findsOneWidget);
      expect(
        find.byKey(const Key('configurationError.details')),
        findsOneWidget,
      );
    });
  });
}

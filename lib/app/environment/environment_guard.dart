// Startup checks that keep QA and production apart. Pure functions, fully
// unit-tested (test/app/environment_test.dart). Any problem stops the app
// with a configuration error; there is never a fallback to another
// environment.
import 'app_environment.dart';

/// Why the app refuses to start. Codes are shown in debug builds only and
/// contain no secrets.
enum EnvironmentProblem {
  /// The build names no known flavor.
  unknownFlavor,

  /// This environment's Firebase project is not set up yet.
  firebaseNotConfigured,

  /// The Firebase options or the native Android configuration
  /// (google-services.json) name a different project.
  firebaseProjectMismatch,

  /// A QA build would use a production resource.
  qaUsesProduction,

  /// Emulators were requested where they are not allowed.
  emulatorsNotAllowed,

  /// The file service URL is not HTTPS.
  insecureFileStorage,
}

class EnvironmentException implements Exception {
  const EnvironmentException(this.problems);
  final List<EnvironmentProblem> problems;

  @override
  String toString() =>
      'EnvironmentException(${problems.map((p) => p.name).join(', ')})';
}

/// The environment named by the build flavor. iOS has no flavors and only
/// a production configuration, so no flavor on iOS means production; on
/// Android a build without a flavor does not exist.
AppEnvironment environmentForFlavor(String? flavor, {required bool isIOS}) =>
    switch (flavor) {
      'qa' => AppEnvironment.qa,
      'prod' => AppEnvironment.production,
      null when isIOS => AppEnvironment.production,
      _ => throw const EnvironmentException([EnvironmentProblem.unknownFlavor]),
    };

/// Problems of [config] when the app is about to use [firebaseProjectId]
/// (from the Firebase options, and again from the initialized app).
List<EnvironmentProblem> checkEnvironment(
  EnvironmentConfig config, {
  required String firebaseProjectId,
  required bool emulatorsRequested,
  required Set<String> productionIdentifiers,
}) {
  final problems = <EnvironmentProblem>[];
  final expected = config.expectedFirebaseProjectId;
  if (expected.isEmpty) {
    problems.add(EnvironmentProblem.firebaseNotConfigured);
  } else if (firebaseProjectId != expected) {
    problems.add(EnvironmentProblem.firebaseProjectMismatch);
  }
  final storageUrl = config.fileStorage?.url;
  if (!config.isProduction &&
      (productionIdentifiers.contains(expected) ||
          productionIdentifiers.contains(firebaseProjectId) ||
          (storageUrl != null && productionIdentifiers.contains(storageUrl)))) {
    problems.add(EnvironmentProblem.qaUsesProduction);
  }
  if (emulatorsRequested && !config.allowsEmulators) {
    problems.add(EnvironmentProblem.emulatorsNotAllowed);
  }
  if (storageUrl != null && !storageUrl.startsWith('https://')) {
    problems.add(EnvironmentProblem.insecureFileStorage);
  }
  return problems;
}

/// Throws [EnvironmentException] if [checkEnvironment] finds a problem.
void ensureEnvironment(
  EnvironmentConfig config, {
  required String firebaseProjectId,
  required bool emulatorsRequested,
  required Set<String> productionIdentifiers,
}) {
  final problems = checkEnvironment(
    config,
    firebaseProjectId: firebaseProjectId,
    emulatorsRequested: emulatorsRequested,
    productionIdentifiers: productionIdentifiers,
  );
  if (problems.isNotEmpty) throw EnvironmentException(problems);
}

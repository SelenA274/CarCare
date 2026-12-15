// Startup checks of the environment configuration. Pure functions, fully
// unit-tested (test/app/environment_test.dart). Any problem stops the app
// with a configuration error before anything is contacted.
import 'app_environment.dart';

/// Why the app refuses to start. Codes are shown in debug builds only and
/// contain no secrets.
enum EnvironmentProblem {
  /// The Firebase project is not set up.
  firebaseNotConfigured,

  /// The Firebase options or the native Android configuration
  /// (google-services.json) name a different project.
  firebaseProjectMismatch,

  /// Local emulators or simulators were requested outside a debug build.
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

/// Problems of [config] when the app is about to use [firebaseProjectId]
/// (from the Firebase options, and again from the initialized app).
/// Emulators (and the AI simulator / device file store) are allowed in
/// debug builds only.
List<EnvironmentProblem> checkEnvironment(
  EnvironmentConfig config, {
  required String firebaseProjectId,
  required bool emulatorsRequested,
  required bool isDebugBuild,
}) {
  final problems = <EnvironmentProblem>[];
  final expected = config.expectedFirebaseProjectId;
  if (expected.isEmpty) {
    problems.add(EnvironmentProblem.firebaseNotConfigured);
  } else if (firebaseProjectId != expected) {
    problems.add(EnvironmentProblem.firebaseProjectMismatch);
  }
  if (emulatorsRequested && !isDebugBuild) {
    problems.add(EnvironmentProblem.emulatorsNotAllowed);
  }
  final storageUrl = config.fileStorage?.url;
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
  required bool isDebugBuild,
}) {
  final problems = checkEnvironment(
    config,
    firebaseProjectId: firebaseProjectId,
    emulatorsRequested: emulatorsRequested,
    isDebugBuild: isDebugBuild,
  );
  if (problems.isNotEmpty) throw EnvironmentException(problems);
}

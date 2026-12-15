import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

import '../../shared/files/supabase_file_store.dart';

/// The isolated environments the same app code runs in
/// (docs/environments.md).
enum AppEnvironment {
  /// Test resources only: the QA Firebase project, the QA Supabase project
  /// and synthetic data. Android flavor `qa`.
  qa,

  /// Real users and data: Firebase project `carcare-f449a`. Android
  /// flavor `prod`.
  production,
}

/// Everything that differs between environments, in one place. Values are
/// public client identifiers only; secrets never appear here.
class EnvironmentConfig {
  const EnvironmentConfig({
    required this.environment,
    required this.label,
    required this.firebaseOptions,
    required this.expectedFirebaseProjectId,
    required this.fileStorage,
    required this.allowsEmulators,
    this.aiModel = '',
  });

  final AppEnvironment environment;

  /// Short, non-secret name shown in debug logs and, for QA, on the banner.
  final String label;

  /// Firebase client options of this environment's project. A function, so
  /// a missing configuration fails when it is used, with a clear error.
  final FirebaseOptions Function() firebaseOptions;

  /// The Firebase project this environment must run against; empty while
  /// the project is not set up yet.
  final String expectedFirebaseProjectId;

  /// The file service of this environment's Supabase project; `null` while
  /// none is designated (photos are then unavailable, with a message).
  final SupabaseStorageConfig? fileStorage;

  /// Whether the local Firebase emulators may replace the real backend
  /// (debug builds of QA only).
  final bool allowsEmulators;

  /// The Gemini model used through Firebase AI Logic (invoice scanning, AI
  /// assistant); empty while AI is not set up for this environment's
  /// Firebase project (AI features are then not offered).
  final String aiModel;

  bool get hasAi => aiModel.isNotEmpty;

  bool get isProduction => environment == AppEnvironment.production;
}

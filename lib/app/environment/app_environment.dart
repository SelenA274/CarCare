import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

import '../../shared/files/supabase_file_store.dart';

/// The app's single environment, in one place (docs/architecture/environments.md).
/// Values are public client identifiers only; secrets never appear here.
class EnvironmentConfig {
  const EnvironmentConfig({
    required this.label,
    required this.firebaseOptions,
    required this.expectedFirebaseProjectId,
    required this.fileStorage,
    this.aiModel = '',
  });

  /// Short, non-secret name shown in debug logs.
  final String label;

  /// Firebase client options of the project. A function, so a missing
  /// configuration fails when it is used, with a clear error.
  final FirebaseOptions Function() firebaseOptions;

  /// The Firebase project the app must run against.
  final String expectedFirebaseProjectId;

  /// The Supabase file service; `null` while none is designated (photos
  /// and invoice files are then unavailable, with a message).
  final SupabaseStorageConfig? fileStorage;

  /// The Gemini model used through Firebase AI Logic (invoice scanning, AI
  /// assistant); empty while AI is not set up for the Firebase project (AI
  /// features are then not offered).
  final String aiModel;

  bool get hasAi => aiModel.isNotEmpty;
}

// The app's single environment definition. The ONLY place in the app with
// the Firebase project id and the Supabase URL (public client values;
// secrets never belong here). See docs/architecture/environments.md.
import '../../firebase_options.dart';
import '../../shared/files/supabase_file_store.dart';
import 'app_environment.dart';

/// The Firebase project shared by the whole team.
const String firebaseProjectId = 'carcare-f449a';

/// The Supabase project URL, e.g. `https://<ref>.supabase.co`; empty until
/// a Supabase project is designated (photos are then unavailable).
const String supabaseUrl = 'https://zcwzyydaknygvvddimeo.supabase.co';

/// The Gemini model for Firebase AI Logic (master PRD §11: Gemini
/// Developer API, free tier). A fast multimodal model that reads images and
/// PDFs. Checked against the Firebase AI Logic model list on 15/12/2026:
/// stable, no shutdown date, billing not required.
const String defaultAiModel = 'gemini-3.5-flash-lite';

final EnvironmentConfig appEnvironment = EnvironmentConfig(
  label: 'CarCare',
  firebaseOptions: () => DefaultFirebaseOptions.currentPlatform,
  expectedFirebaseProjectId: firebaseProjectId,
  fileStorage: supabaseUrl.isEmpty
      ? null
      : SupabaseStorageConfig(url: supabaseUrl),
  // Firebase AI Logic (Gemini Developer API) is set up in carcare-f449a and
  // App Check is active (debug provider in debug builds, Play Integrity in
  // release). Set to '' to turn invoice scanning and the AI assistant off.
  // See docs/features/INV-invoice-scanning.md §6.
  aiModel: defaultAiModel,
);

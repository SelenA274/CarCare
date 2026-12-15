// The app's single environment definition. The ONLY place in the app with
// the Firebase project id and the Supabase URL (public client values;
// secrets never belong here). See docs/environments.md.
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
/// PDFs. Not used while [appEnvironment] has AI disabled.
const String defaultAiModel = 'gemini-3.5-flash-lite';

final EnvironmentConfig appEnvironment = EnvironmentConfig(
  label: 'CarCare',
  firebaseOptions: () => DefaultFirebaseOptions.currentPlatform,
  expectedFirebaseProjectId: firebaseProjectId,
  fileStorage: supabaseUrl.isEmpty
      ? null
      : SupabaseStorageConfig(url: supabaseUrl),
  // Disabled until Firebase AI Logic and App Check are set up and verified
  // in carcare-f449a (docs/f7-invoice-scanning.md §6). Set to
  // [defaultAiModel] to enable invoice scanning and the AI assistant.
  aiModel: '',
);

// The two environment definitions. The ONLY place in the app with Firebase
// project ids and Supabase URLs (all public client values; secrets never
// belong here). See docs/environments.md.
import '../../firebase_options.dart' as production_options;
import '../../firebase_options_qa.dart' as qa_options;
import '../../shared/files/supabase_file_store.dart';
import 'app_environment.dart';

/// The production Firebase project. Test builds must never use it.
const String productionFirebaseProjectId = 'carcare-f449a';

/// The production Supabase project URL; empty until one is designated.
const String productionSupabaseUrl = '';

/// The QA Firebase project id; set when the QA project exists.
const String qaFirebaseProjectId = 'carcare-qa-1xr3y';

/// The QA Supabase project URL, e.g. `https://<ref>.supabase.co`; set when
/// the QA project exists.
const String qaSupabaseUrl = '';

SupabaseStorageConfig? _storage(String url) =>
    url.isEmpty ? null : SupabaseStorageConfig(url: url);

final EnvironmentConfig productionEnvironment = EnvironmentConfig(
  environment: AppEnvironment.production,
  label: 'PRODUCTION',
  firebaseOptions: () =>
      production_options.DefaultFirebaseOptions.currentPlatform,
  expectedFirebaseProjectId: productionFirebaseProjectId,
  fileStorage: _storage(productionSupabaseUrl),
  allowsEmulators: false,
  // Not enabled yet: Firebase AI Logic and App Check must first be set up
  // in the production project (docs/f7-invoice-scanning.md).
  aiModel: '',
);

final EnvironmentConfig qaEnvironment = EnvironmentConfig(
  environment: AppEnvironment.qa,
  label: 'TEST',
  firebaseOptions: () => qa_options.DefaultFirebaseOptions.currentPlatform,
  expectedFirebaseProjectId: qaFirebaseProjectId,
  fileStorage: _storage(qaSupabaseUrl),
  allowsEmulators: true,
  aiModel: defaultAiModel,
);

/// The Gemini model for Firebase AI Logic (master PRD §11: Gemini
/// Developer API, free tier). A fast multimodal model that reads images and
/// PDFs.
const String defaultAiModel = 'gemini-3.5-flash-lite';

/// Production identifiers that a QA configuration must never contain.
Set<String> get productionIdentifiers => {
  productionFirebaseProjectId,
  if (productionSupabaseUrl.isNotEmpty) productionSupabaseUrl,
};

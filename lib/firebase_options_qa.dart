// PLACEHOLDER – replace by running, in the repository root:
//
//   flutterfire configure --project=<QA Firebase project id> \
//     --out=lib/firebase_options_qa.dart --platforms=android \
//     --android-package-name=com.carcare.car_care.test \
//     --android-out=android/app/src/qa/google-services.json
//
// (see docs/environments.md). Until then the QA environment refuses to
// start with a clear configuration error; it never falls back to the
// production project.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'The QA Firebase project is not configured yet '
    '(lib/firebase_options_qa.dart is a placeholder).',
  );
}

// Opt-in accuracy run of the REAL invoice extraction: every synthetic
// invoice of test/fixtures/invoices is validated like a picked file and
// read by the app's AiInvoiceExtractor through Gemini (Firebase AI Logic
// in carcare-f449a, App Check debug provider). Like gemini_smoke_test.dart
// it contacts the real project: one request per fixture, counted against
// the free-tier quota. It reads and writes NO Firestore or Supabase data.
//
// The fixtures are synthetic (fictional data). They are NOT real printed
// invoices and do not count towards INV-AC-09
// (docs/features/INV-invoice-scanning.md §5.2).
//
//   dart run tool/embed_invoice_fixtures.dart
//   flutter test integration_test/gemini_invoice_extraction_test.dart \
//     -d <android-emulator-id> --dart-define-from-file=config/dev.local.json
//
// Prints one "[gemini-invoice]" JSON line per fixture (raw answer, the
// values the review screen would show, and a verdict per field) and a
// summary. Fails only when a request fails or a description contains
// customer or business details (prompt rule, INV-FR-12); accuracy is
// reported, not asserted.
import 'dart:convert';

import 'package:car_care/app/environment/environments.dart';
import 'package:car_care/features/invoices/data/ai_invoice_extractor.dart';
import 'package:car_care/features/invoices/domain/invoice_extraction.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/ai/firebase_ai_service.dart';
import 'package:car_care/shared/ai/guarded_ai_service.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'fixtures/invoice_fixtures.g.dart';

const String _appCheckDebugToken = String.fromEnvironment(
  'APP_CHECK_DEBUG_TOKEN',
);

/// Keeps the free-tier rate (and GuardedAiService's 10 per minute).
const Duration _pause = Duration(seconds: 7);

/// Records the raw answer of each request.
class _RecordingAiService implements AiService {
  _RecordingAiService(this._inner);

  final AiService _inner;
  String? lastText;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    lastText = null;
    final response = await _inner.generate(request);
    lastText = response.text;
    return response;
  }
}

/// correct / missing (nothing read where a value was expected) / wrong (a
/// value that is not the expected one, including a value where nothing
/// was expected).
String _verdict(Object? actual, Object? expected) {
  if (actual == expected) return 'correct';
  if (actual == null) return 'missing';
  return 'wrong';
}

String? _isoDate(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real Gemini reads the synthetic invoices', (_) async {
    expect(
      _appCheckDebugToken,
      isNotEmpty,
      reason: 'pass --dart-define-from-file=config/dev.local.json',
    );
    expect(appEnvironment.hasAi, isTrue, reason: 'aiModel is not set');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    expect(Firebase.app().options.projectId, firebaseProjectId);
    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(debugToken: _appCheckDebugToken),
    );

    final recorder = _RecordingAiService(
      GuardedAiService(FirebaseAiService(modelName: appEnvironment.aiModel)),
    );
    final extractor = AiInvoiceExtractor(recorder);
    final manifest = jsonDecode(invoiceManifestJson) as Map<String, dynamic>;
    final fixtures = (manifest['fixtures'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    final failures = <String>[];
    final leaks = <String>[];
    var fields = 0;
    var correct = 0;
    var wrong = 0;
    for (final (index, f) in fixtures.indexed) {
      if (index > 0) await Future<void>.delayed(_pause);
      final id = f['id'] as String;
      final app = f['app'] as Map<String, dynamic>;
      final bytes = base64Decode(invoiceFixtureBase64[f['file']]!);
      // The same validation as a picked file (type from content, ≤ 10 MB).
      final picked = validatePickedFile(bytes, name: f['file'] as String);

      final stopwatch = Stopwatch()..start();
      InvoiceExtraction? result;
      String? failure;
      try {
        result = await extractor.extract(picked);
      } on AiException catch (e) {
        failure = e.failure.name;
        failures.add('$id: ${e.failure.name}');
      }
      stopwatch.stop();

      final keywords = (f['descriptionKeywords'] as List<dynamic>)
          .cast<String>();
      final forbidden = (f['forbidden'] as List<dynamic>).cast<String>();
      final description = result?.description;
      final lower = description?.toLowerCase() ?? '';
      final leaked = [
        for (final word in forbidden)
          if (description != null && description.contains(word)) word,
      ];
      if (leaked.isNotEmpty) leaks.add('$id: $leaked');
      final descriptionVerdict = keywords.isEmpty
          ? _verdict(description, null)
          : description == null
          ? 'missing'
          : (leaked.isEmpty &&
                keywords.any((k) => lower.contains(k.toLowerCase())))
          ? 'correct'
          : 'wrong';
      final verdicts = failure != null
          ? const <String, String>{}
          : {
              'date': _verdict(_isoDate(result!.date), app['date']),
              'type': _verdict(result.type?.name, app['type']),
              'description': descriptionVerdict,
              'cost': _verdict(result.costAgorot, app['costAgorot']),
            };
      fields += 4;
      correct += verdicts.values.where((v) => v == 'correct').length;
      wrong += verdicts.values.where((v) => v == 'wrong').length;

      // ignore: avoid_print
      print(
        '[gemini-invoice] ${jsonEncode({
          'id': id,
          'file': f['file'],
          'ms': stopwatch.elapsedMilliseconds,
          'failure': failure,
          'raw': recorder.lastText == null ? null : jsonDecode(recorder.lastText!),
          'shown': failure != null ? null : {'date': _isoDate(result!.date), 'type': result.type?.name, 'description': description, 'costAgorot': result.costAgorot},
          'verdicts': verdicts,
        })}',
      );
    }
    // ignore: avoid_print
    print(
      '[gemini-invoice] SUMMARY model ${appEnvironment.aiModel} · '
      '${fixtures.length} invoices · $correct/$fields fields correct '
      '(${(100 * correct / fields).toStringAsFixed(1)} %) · $wrong wrong · '
      'failures ${failures.isEmpty ? 'none' : failures}',
    );

    expect(failures, isEmpty, reason: 'every request must get an answer');
    expect(leaks, isEmpty, reason: 'descriptions must not carry identifiers');
  });
}

// Builds assets/data/garages.json, the copy of the Ministry of Transport's
// "Garages and vehicle test centres" dataset that ships with the app
// (GRF-FR-02, GRF PRD §9). Run it before each release:
//
//   dart run tool/build_garages.dart
//   dart run tool/build_garages.dart --from saved_records.json
//
// The app itself never contacts data.gov.il. The build stops, and the
// previous file stays in place, when the dataset's structure changed or a
// town has no centre in tool/garage_finder/towns.tsv.
//
// Source: https://data.gov.il (dataset "musachim"), Creative Commons
// Attribution. Town centres: © OpenStreetMap contributors (ODbL); the last
// column of towns.tsv names the OpenStreetMap object.
import 'dart:convert';
import 'dart:io';

const String _resource = 'bb68386a-a331-4bbc-b668-bba2766d517d';
const String _townsPath = 'tool/garage_finder/towns.tsv';
const String _outputPath = 'assets/data/garages.json';

const String _authorisedGarage = 'מוסך מורשה';
const String _testCentre = 'מכון רישוי';

/// Town values that mean "unknown": such a business is not included.
const Set<String> _unknownTowns = {'', 'לא ידוע קוד 0'};

/// The dataset's trades in each repair group (GRF PRD §9.2), spelled as in
/// the dataset. The order is the order of `RepairGroup` in the app.
const List<List<String>> _groups = [
  // Mechanics
  [
    'מכונאות רכב בנזין',
    'מכונאות רכב דיזל',
    'אוטוטק רכב קל',
    'מכונאות רכב גפ מ',
    'תיקון תיבות הילוכים אוטומטיות',
    'תיקון צנורות פליטה ודודי עמם',
    'תיקון רדיאטורים )מצננים)',
    'תיקון משאבות ומתזים לדיזל',
    'תיקון קרבורטורים',
    'חידוש ושיפוץ מנועים',
  ],
  // Car electrics
  ['חשמלאות רכב', 'תיקון מחוונים', 'חידוש ושיפוץ מכללי חשמל'],
  // Body and paint
  [
    'תיקון מרכבי רכב',
    'צבעות רכב',
    'אוטוטק מרכבי רכב וצביעתם',
    'אוטוטק מרכבי רכב וצביעתם +מסגרות',
  ],
  // Tyres
  ['תיקון והחלפת צמיגים', 'אוטוטק תיקון והחלפת צמיגים'],
  // Suspension and brakes
  [
    'תיקון וכוון מתלים ברכב',
    'רפידות ותופי בלם',
    'תיקון קפיצים ברכב מנועי',
    'שיפוץ מכללי בלמים',
  ],
  // Air conditioning
  ['שירות תיקון למזגן אויר לרכב'],
  // Hybrid and electric
  ['תיקון אחזקת רכב חשמלי/היברידי'],
  // Vehicle checks
  ['בדיקות-רכב )קניה ומכירה)', 'בדיקת רכב לאחר תאונה', 'בדיקות עשן ברכב דיזל'],
];

Future<void> main(List<String> args) async {
  try {
    final records = args.length == 2 && args.first == '--from'
        ? (jsonDecode(await File(args[1]).readAsString()) as List)
              .cast<Map<String, dynamic>>()
        : await _download();
    final json = _build(records, _readTowns(), DateTime.now());
    final output = File(_outputPath);
    await output.parent.create(recursive: true);
    await output.writeAsString(json);
    stdout.writeln('$_outputPath: ${await output.length()} bytes');
  } on _BuildError catch (e) {
    stderr.writeln('Not built: ${e.message}');
    exitCode = 1;
  }
}

class _BuildError implements Exception {
  const _BuildError(this.message);
  final String message;
}

Future<List<Map<String, dynamic>>> _download() async {
  const pageSize = 7000;
  final client = HttpClient()..userAgent = 'datagov-external-client';
  try {
    final records = <Map<String, dynamic>>[];
    while (true) {
      final uri = Uri.https('data.gov.il', '/api/3/action/datastore_search', {
        'resource_id': _resource,
        'limit': '$pageSize',
        'offset': '${records.length}',
      });
      final response = await (await client.getUrl(uri)).close();
      if (response.statusCode != 200) {
        throw _BuildError('data.gov.il answered ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join();
      final page =
          ((jsonDecode(body) as Map)['result'] as Map)['records'] as List;
      records.addAll(page.cast<Map<String, dynamic>>());
      if (page.length < pageSize) return records;
    }
  } finally {
    client.close();
  }
}

/// Spelling in the dataset → the town as shown, with its centre.
Map<String, (String, double, double)> _readTowns() => {
  for (final line in File(_townsPath).readAsLinesSync().skip(1))
    if (line.split('\t') case [
      final source,
      final name,
      final lat,
      final lon,
      _,
    ])
      source: (name, double.parse(lat), double.parse(lon)),
};

String _text(Object? value) =>
    '${value ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();

/// The dataset marks some towns with a trailing "." or "*".
String _town(Object? value) =>
    _text(value).replaceFirst(RegExp(r'[.*\s]+$'), '');

String _build(
  List<Map<String, dynamic>> records,
  Map<String, (String, double, double)> towns,
  DateTime now,
) {
  const fields = [
    'mispar_mosah',
    'shem_mosah',
    'sug_mosah',
    'ktovet',
    'yishuv',
    'telephone',
    'miktzoa',
  ];
  if (records.length < 5000) {
    throw _BuildError('only ${records.length} records');
  }
  final missing = fields.where((f) => !records.first.containsKey(f));
  if (missing.isNotEmpty) throw _BuildError('fields missing: $missing');
  final trades = {for (final r in records) _text(r['miktzoa'])};
  final unknown = _groups.expand((g) => g).where((t) => !trades.contains(t));
  if (unknown.isNotEmpty) throw _BuildError('trades missing: $unknown');

  // One row per business and trade: merged into one business.
  final businesses = <int, Map<String, dynamic>>{};
  final groups = <int, int>{};
  for (final r in records) {
    final id = r['mispar_mosah'] as int;
    businesses.putIfAbsent(id, () => r);
    var mask = groups[id] ?? 0;
    for (var g = 0; g < _groups.length; g++) {
      if (_groups[g].contains(_text(r['miktzoa']))) mask |= 1 << g;
    }
    groups[id] = mask;
  }

  final usedTowns = <String, int>{};
  final townRows = <List<Object>>[];
  final rows = <List<Object>>[];
  final withoutCentre = <String>{};
  var withoutTown = 0;
  for (final MapEntry(key: id, value: r) in businesses.entries) {
    final type = _text(r['sug_mosah']);
    final isTest = type == _testCentre;
    if (!isTest && (type != _authorisedGarage || groups[id] == 0)) continue;
    final source = _town(r['yishuv']);
    if (_unknownTowns.contains(source)) {
      withoutTown++;
      continue;
    }
    final town = towns[source];
    if (town == null) {
      withoutCentre.add(source);
      continue;
    }
    final (name, lat, lon) = town;
    final index = usedTowns.putIfAbsent(name, () {
      townRows.add([name, lat, lon]);
      return townRows.length - 1;
    });
    final phone = _text(r['telephone']);
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    // The professional manager's name (menahel_miktzoa) is never copied
    // (GRF-FR-15).
    rows.add([
      id,
      _text(r['shem_mosah']),
      isTest ? 1 : 0,
      _text(r['ktovet']),
      index,
      digits.length < 6 ? '' : phone,
      isTest ? 0 : groups[id]!,
    ]);
  }
  if (withoutCentre.isNotEmpty) {
    throw _BuildError('add these towns to $_townsPath: $withoutCentre');
  }
  rows.sort((a, b) => (a[0] as int).compareTo(b[0] as int));
  final date = now.toIso8601String().substring(0, 10);
  final tests = rows.where((r) => r[2] == 1).length;
  stdout.writeln(
    '$date: ${businesses.length} businesses, ${rows.length - tests} garages '
    'and $tests test centres included in ${townRows.length} towns; '
    '$withoutTown left out without a town',
  );
  // One business per line keeps the diff of a new copy readable.
  return '{"date":"$date",\n"towns":[\n'
      '${townRows.map(jsonEncode).join(',\n')}\n],\n"garages":[\n'
      '${rows.map(jsonEncode).join(',\n')}\n]}\n';
}

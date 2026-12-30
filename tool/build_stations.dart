// Builds assets/data/stations.json, the copy of two public datasets that
// ships with the app: fuel stations and charging sites (FSF-FR-02, FSF PRD
// §9). Run it before each release:
//
//   dart run tool/build_stations.dart --charging agg_charge_stations.zip
//   dart run tool/build_stations.dart --charging <zip> --fuel <saved.json>
//
// Download the zip ("AGG_CHARGE_STATIONS_SHP") from data.gov.il in a browser:
// only that file has the positions of the charging sites. The fuel stations
// are read from data.gov.il's API, or from a saved answer of it (--fuel).
//
// The app itself never contacts data.gov.il. The build stops, and the
// previous file stays in place, when the structure of a dataset changed or
// the zip is not the version published now.
//
// Sources: https://data.gov.il, datasets "gas-station" (Ministry of Energy)
// and "agg_charge_stations" (Ministry of Transport, Creative Commons
// Attribution). Town centres: © OpenStreetMap contributors (ODbL), the same
// list as Garage Finder (tool/garage_finder/towns.tsv).
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const String _fuelDataset = 'gas-station';
const String _chargingDataset = 'agg_charge_stations';
const String _chargingResource = 'AGG_CHARGE_STATIONS_SHP';
const String _townsPath = 'tool/garage_finder/towns.tsv';
const String _outputPath = 'assets/data/stations.json';

/// Spellings of one company in the datasets → the name shown (FSF-FR-08).
const Map<String, String> _sameCompany = {
  'דור-אלון': 'דור אלון',
  'LishatechCPW': 'Lishatech',
  'ZenEvCEP': 'ZenEv',
};

/// Charging sites for authorised users only are left out (FSF-FR-02).
const String _authorisedOnly = 'מורשים';

class _BuildError implements Exception {
  const _BuildError(this.message);
  final String message;
}

Future<void> main(List<String> args) async {
  try {
    final options = _options(args);
    final fuelInfo = await _resource(_fuelDataset, (r) => true);
    final chargingInfo = await _resource(
      _chargingDataset,
      (r) => r['name'] == _chargingResource,
    );
    final zip = await File(options['--charging']!).readAsBytes();
    if (zip.length != chargingInfo['size']) {
      throw _BuildError(
        'the zip has ${zip.length} bytes and the published one '
        '${chargingInfo['size']}: download it again',
      );
    }
    final fuelFile = options['--fuel'];
    final fuel = _fuel(
      fuelFile == null
          ? await _api('datastore_search', {
              'resource_id': '${fuelInfo['id']}',
              'limit': '10000',
            })
          : _result(await File(fuelFile).readAsString()),
    );
    final charging = _charging(_unzip(zip));
    final json = _encode(
      fuelDate: _dateInName('${fuelInfo['name']}'),
      chargingDate: '${chargingInfo['last_modified']}'.substring(0, 10),
      fuel: fuel,
      charging: charging,
    );
    await File(_outputPath).writeAsString(json);
    stdout.writeln('$_outputPath: ${utf8.encode(json).length} bytes');
  } on _BuildError catch (e) {
    stderr.writeln('Not built: ${e.message}');
    exitCode = 1;
  }
}

Map<String, String> _options(List<String> args) {
  final options = {
    for (var i = 0; i + 1 < args.length; i += 2) args[i]: args[i + 1],
  };
  if (args.length.isOdd ||
      !options.containsKey('--charging') ||
      options.keys.any((k) => k != '--charging' && k != '--fuel')) {
    throw const _BuildError('usage: --charging <zip> [--fuel <saved.json>]');
  }
  return options;
}

// data.gov.il

Map<String, dynamic> _result(String body) =>
    (jsonDecode(body) as Map)['result'] as Map<String, dynamic>;

Future<Map<String, dynamic>> _api(
  String action,
  Map<String, String> query,
) async {
  final client = HttpClient()..userAgent = 'datagov-external-client';
  try {
    final uri = Uri.https('data.gov.il', '/api/3/action/$action', query);
    final response = await (await client.getUrl(uri)).close();
    if (response.statusCode != 200) {
      throw _BuildError('data.gov.il answered ${response.statusCode}');
    }
    return _result(await response.transform(utf8.decoder).join());
  } finally {
    client.close();
  }
}

Future<Map<String, dynamic>> _resource(
  String dataset,
  bool Function(Map<String, dynamic>) test,
) async {
  final info = await _api('package_show', {'id': dataset});
  final found = (info['resources'] as List)
      .cast<Map<String, dynamic>>()
      .where(test)
      .toList();
  if (found.length != 1) {
    throw _BuildError('$dataset: ${found.length} matching files');
  }
  return found.single;
}

/// "… נכון ל-1.12.25" → 2025-12-01.
String _dateInName(String name) {
  final match = RegExp(r'(\d{1,2})\.(\d{1,2})\.(\d{2,4})').firstMatch(name);
  if (match == null) throw _BuildError('no date in "$name"');
  final year = int.parse(match[3]!);
  return '${year < 100 ? 2000 + year : year}-'
      '${match[2]!.padLeft(2, '0')}-${match[1]!.padLeft(2, '0')}';
}

// The two datasets

typedef _Station = ({
  int id,
  String name,
  String company,
  String address,
  double latitude,
  double longitude,
  int fast,
  int slow,
});

String _text(Object? value) =>
    '${value ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();

String _company(Object? value) {
  final name = _text(value);
  return _sameCompany[name] ?? name;
}

List<_Station> _fuel(Map<String, dynamic> result) {
  const id = 'מס_מינהל_הדלק';
  const fields = [id, 'חברה', 'שם_תחנה', 'כתובת', 'רשות_מקומית', 'X', 'Y'];
  final records = (result['records'] as List).cast<Map<String, dynamic>>();
  if (records.length < 1000 || records.length != result['total']) {
    throw _BuildError('fuel: ${records.length} of ${result['total']} records');
  }
  final missing = fields.where((f) => !records.first.containsKey(f));
  if (missing.isNotEmpty) throw _BuildError('fuel: fields missing: $missing');

  final stations = <_Station>[];
  for (final r in records) {
    final x = num.tryParse('${r['X']}');
    final y = num.tryParse('${r['Y']}');
    if (x == null || y == null) continue; // no position (FSF PRD §6.4)
    // The dataset's own latitude and longitude are not used: in most rows
    // they were made without the datum shift and are about 77 m off.
    final (latitude, longitude) = _fromIsraelGrid(x.toDouble(), y.toDouble());
    final address = _text(r['כתובת']);
    stations.add((
      id: int.parse('${r[id]}'),
      name: _text(r['שם_תחנה']),
      company: _company(r['חברה']),
      address: address.isEmpty ? _text(r['רשות_מקומית']) : address,
      latitude: latitude,
      longitude: longitude,
      fast: 0,
      slow: 0,
    ));
  }
  stdout.writeln('fuel: ${records.length} stations, ${stations.length} shown');
  return stations;
}

List<_Station> _charging(Map<String, Uint8List> files) {
  Uint8List file(String extension) => files.entries
      .firstWhere(
        (f) => f.key.toLowerCase().endsWith(extension),
        orElse: () => throw _BuildError('charging: no $extension in the zip'),
      )
      .value;
  if (!latin1.decode(file('.prj')).contains('"Israel_TM_Grid"') ||
      latin1.decode(file('.cpg')).trim() != 'UTF-8') {
    throw const _BuildError('charging: another grid or text encoding');
  }

  // Attributes (dBASE): a header, a description per field, then rows.
  final dbf = file('.dbf');
  final header = ByteData.sublistView(dbf);
  final count = header.getUint32(4, Endian.little);
  final start = header.getUint16(8, Endian.little);
  final rowLength = header.getUint16(10, Endian.little);
  final fields = <String, (int, int)>{};
  var offset = 1; // each row starts with a deletion mark
  for (var i = 32; dbf[i] != 0x0D; i += 32) {
    final name = latin1.decode(dbf.sublist(i, i + 11)).split('\u0000').first;
    fields[name] = (offset, dbf[i + 16]);
    offset += dbf[i + 16];
  }
  const wanted = ['OBJECTID', 'op', 'name', 'Address', 'cnt_fast', 'cnt_slow'];
  final missing = wanted.where((f) => !fields.containsKey(f));
  if (missing.isNotEmpty) {
    throw _BuildError('charging: fields missing: $missing');
  }

  // Positions: 100 bytes, then 28 for each point, in the order of the rows.
  final shp = ByteData.sublistView(file('.shp'));
  if (count < 1500 ||
      shp.getInt32(32, Endian.little) != 1 ||
      shp.lengthInBytes != 100 + count * 28) {
    throw _BuildError('charging: $count rows do not match the positions');
  }

  final stations = <_Station>[];
  for (var i = 0; i < count; i++) {
    final row = start + i * rowLength;
    String value(String field) {
      final (from, length) = fields[field]!;
      return _text(
        utf8.decode(
          dbf.sublist(row + from, row + from + length),
          allowMalformed: true, // a long name may be cut inside a letter
        ),
      );
    }

    final name = value('name').replaceAll('\uFFFD', '');
    if (dbf[row] == 0x2A || name.contains(_authorisedOnly)) continue;
    final point = 100 + i * 28 + 12;
    final (latitude, longitude) = _fromIsraelGrid(
      shp.getFloat64(point, Endian.little),
      shp.getFloat64(point + 8, Endian.little),
    );
    stations.add((
      id: double.parse(value('OBJECTID')).round(),
      name: name,
      company: _company(value('op')),
      address: value('Address'),
      latitude: latitude,
      longitude: longitude,
      fast: int.parse(value('cnt_fast')),
      slow: int.parse(value('cnt_slow')),
    ));
  }
  stdout.writeln(
    'charging: $count sites, ${stations.length} shown, '
    '${stations.where((s) => s.fast > 0).length} with fast charging',
  );
  return stations;
}

/// The files of a zip (stored or deflated).
Map<String, Uint8List> _unzip(Uint8List zip) {
  final data = ByteData.sublistView(zip);
  int u16(int at) => data.getUint16(at, Endian.little);
  int u32(int at) => data.getUint32(at, Endian.little);
  var end = zip.length - 22;
  while (end >= 0 && u32(end) != 0x06054b50) {
    end--;
  }
  if (end < 0) throw const _BuildError('charging: not a zip file');
  final files = <String, Uint8List>{};
  var entry = u32(end + 16);
  for (var i = 0; i < u16(end + 10); i++) {
    final nameLength = u16(entry + 28);
    final name = utf8.decode(
      zip.sublist(entry + 46, entry + 46 + nameLength),
      allowMalformed: true,
    );
    final local = u32(entry + 42);
    final from = local + 30 + u16(local + 26) + u16(local + 28);
    final bytes = zip.sublist(from, from + u32(entry + 20));
    files[name] = u16(entry + 10) == 0
        ? bytes
        : Uint8List.fromList(ZLibDecoder(raw: true).convert(bytes));
    entry += 46 + nameLength + u16(entry + 30) + u16(entry + 32);
  }
  return files;
}

// Israel TM Grid (EPSG:2039) → WGS84

const double _a = 6378137; // GRS80
const double _f = 1 / 298.257222101;
const double _e2 = _f * (2 - _f);

/// Latitude and longitude in degrees, WGS84. Checked on 30/12/2026 against
/// about 990 fuel stations of OpenStreetMap: no systematic offset, and a
/// median distance of 15 m.
(double, double) _fromIsraelGrid(double x, double y) {
  const scale = 1.0000067;
  const latitudeOfOrigin = 31.73439361111111 * pi / 180;
  const centralMeridian = 35.20451694444445 * pi / 180;
  double meridian(double p) =>
      _a *
      ((1 - _e2 / 4 - 3 * _e2 * _e2 / 64 - 5 * pow(_e2, 3) / 256) * p -
          (3 * _e2 / 8 + 3 * _e2 * _e2 / 32 + 45 * pow(_e2, 3) / 1024) *
              sin(2 * p) +
          (15 * _e2 * _e2 / 256 + 45 * pow(_e2, 3) / 1024) * sin(4 * p) -
          (35 * pow(_e2, 3) / 3072) * sin(6 * p));

  // Inverse Transverse Mercator (Snyder, "Map Projections", §8).
  final mu =
      (meridian(latitudeOfOrigin) + (y - 626907.39) / scale) /
      (_a * (1 - _e2 / 4 - 3 * _e2 * _e2 / 64 - 5 * pow(_e2, 3) / 256));
  final e1 = (1 - sqrt(1 - _e2)) / (1 + sqrt(1 - _e2));
  final p =
      mu +
      (3 * e1 / 2 - 27 * pow(e1, 3) / 32) * sin(2 * mu) +
      (21 * e1 * e1 / 16 - 55 * pow(e1, 4) / 32) * sin(4 * mu) +
      (151 * pow(e1, 3) / 96) * sin(6 * mu);
  const ep = _e2 / (1 - _e2);
  final c = ep * pow(cos(p), 2);
  final t = pow(tan(p), 2);
  final n = _a / sqrt(1 - _e2 * pow(sin(p), 2));
  final r = _a * (1 - _e2) / pow(1 - _e2 * pow(sin(p), 2), 1.5);
  final d = (x - 219529.584) / (n * scale);
  final latitude =
      p -
      (n * tan(p) / r) *
          (d * d / 2 -
              (5 + 3 * t + 10 * c - 4 * c * c - 9 * ep) * pow(d, 4) / 24 +
              (61 + 90 * t + 298 * c + 45 * t * t - 252 * ep - 3 * c * c) *
                  pow(d, 6) /
                  720);
  final longitude =
      centralMeridian +
      (d -
              (1 + 2 * t + c) * pow(d, 3) / 6 +
              (5 - 2 * c + 28 * t - 3 * c * c + 8 * ep + 24 * t * t) *
                  pow(d, 5) /
                  120) /
          cos(p);
  return _toWgs84(latitude, longitude);
}

/// The datum shift Israel 1993 → WGS84: metres, arc seconds, millionths.
(double, double) _toWgs84(double latitude, double longitude) {
  final (tx, ty, tz) = (23.772, 17.49, 17.859);
  const second = pi / 648000;
  final (rx, ry, rz) = (-0.3132 * second, -1.85274 * second, 1.67299 * second);
  const m = 1 - 5.4262e-6;
  double radius(double p) => _a / sqrt(1 - _e2 * pow(sin(p), 2));

  final n = radius(latitude);
  final x = n * cos(latitude) * cos(longitude);
  final y = n * cos(latitude) * sin(longitude);
  final z = n * (1 - _e2) * sin(latitude);
  final x2 = tx + m * (x - rz * y + ry * z);
  final y2 = ty + m * (rz * x + y - rx * z);
  final z2 = tz + m * (-ry * x + rx * y + z);

  final flat = sqrt(x2 * x2 + y2 * y2);
  var p = atan2(z2, flat * (1 - _e2));
  for (var i = 0; i < 6; i++) {
    p = atan2(z2 + _e2 * radius(p) * sin(p), flat);
  }
  return (p * 180 / pi, atan2(y2, x2) * 180 / pi);
}

// The file

String _encode({
  required String fuelDate,
  required String chargingDate,
  required List<_Station> fuel,
  required List<_Station> charging,
}) {
  final towns = <String, List<Object>>{
    for (final line in File(_townsPath).readAsLinesSync().skip(1))
      if (line.split('\t') case [_, final name, final lat, final lon, _])
        name: [name, double.parse(lat), double.parse(lon)],
  };
  // Five decimals: about one metre.
  double round(double degrees) => double.parse(degrees.toStringAsFixed(5));

  String rows(List<_Station> stations, List<String> companies, bool points) {
    if (stations.map((s) => s.id).toSet().length != stations.length) {
      throw const _BuildError('an id appears twice');
    }
    for (final s in stations) {
      if (s.name.isEmpty || s.company.isEmpty) {
        throw _BuildError('no name or company: $s');
      }
      if (s.latitude < 29.4 ||
          s.latitude > 33.4 ||
          s.longitude < 34.2 ||
          s.longitude > 35.95) {
        throw _BuildError('outside the area of the datasets: $s');
      }
    }
    return ([...stations]..sort((a, b) => a.id.compareTo(b.id)))
        .map(
          (s) => jsonEncode([
            s.id,
            s.name,
            companies.indexOf(s.company),
            s.address,
            round(s.latitude),
            round(s.longitude),
            if (points) ...[s.fast, s.slow],
          ]),
        )
        .join(',\n');
  }

  List<String> companies(List<_Station> stations) =>
      {for (final s in stations) s.company}.toList()..sort();
  final fuelCompanies = companies(fuel);
  final chargingCompanies = companies(charging);
  // One station per line keeps the diff of a new copy readable.
  return '{"fuelDate":"$fuelDate","chargingDate":"$chargingDate",\n'
      '"fuelCompanies":${jsonEncode(fuelCompanies)},\n'
      '"chargingCompanies":${jsonEncode(chargingCompanies)},\n'
      '"towns":[\n${towns.values.map(jsonEncode).join(',\n')}\n],\n'
      '"fuel":[\n${rows(fuel, fuelCompanies, false)}\n],\n'
      '"charging":[\n${rows(charging, chargingCompanies, true)}\n]}\n';
}

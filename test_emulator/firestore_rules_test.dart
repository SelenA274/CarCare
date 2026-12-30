// Firestore Security Rules tests against a LOCAL, ISOLATED Firestore
// Emulator.
//
// Never contacts a real Firebase project. These tests DELETE all emulator
// data, so they run against a separate emulator instance (port 8180,
// emulator-only project "demo-carcare-isolated", firebase.isolated.json),
// never against the emulator used for manual testing (port 8080). The
// instance is started and stopped by:
//
//   firebase emulators:exec --config firebase.isolated.json \
//     --project demo-carcare-isolated --only firestore \
//     "flutter test test_emulator"
//
// Identities are unsigned test tokens, which only the emulator accepts.
//
// Traceability: GAR-FR-10 / AC-09 (owner only), GAR-FR-02 / AC-03 and
// GAR-FR-06 / AC-05, GAR-FR-13 / AC-14 (server-side validation), GAR-FR-08 (archive is
// read-only, no restore), GAR-FR-09 (delete only after marking);
// Maintenance Log MNT-FR-01/07/08, Fuel Log FUEL-FR-01/02, Expenses
// EXP-FR-01/02 (owner only, active vehicle, validated fields), FR-036
// (next-service reminder); Service Reminders REM-FR-01/02/04/05/07/10/11
// (vehicle-date reminders, states, completion with a linked record).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

const _host = String.fromEnvironment(
  'FIRESTORE_EMULATOR_HOST',
  defaultValue: '127.0.0.1:8180',
);
const _project = String.fromEnvironment(
  'EMULATOR_PROJECT_ID',
  defaultValue: 'demo-carcare-isolated',
);
const _db = 'projects/$_project/databases/(default)/documents';

/// An unsigned ID token for [uid] (accepted by the emulator only).
String _token(String uid) {
  String b64(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'none', 'typ': 'JWT'})}.${b64({
    'iss': 'https://securetoken.google.com/$_project',
    'aud': _project,
    'auth_time': now,
    'user_id': uid,
    'sub': uid,
    'iat': now,
    'exp': now + 3600,
    'firebase': {'identities': {}, 'sign_in_provider': 'password'},
  })}.';
}

/// Admin access that bypasses the rules (test setup only).
const _admin = 'owner';

class _Response {
  _Response(this.status, this.body);
  final int status;
  final String body;
  bool get ok => status == 200;
}

Future<_Response> _request(
  String method,
  String path, {
  String? auth,
  Object? body,
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://$_host/v1/$path'),
    );
    if (auth != null) request.headers.set('Authorization', 'Bearer $auth');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    return _Response(
      response.statusCode,
      await response.transform(utf8.decoder).join(),
    );
  } finally {
    client.close();
  }
}

Map<String, Object?> _value(Object? v) => switch (v) {
  null => {'nullValue': null},
  bool b => {'booleanValue': b},
  int i => {'integerValue': '$i'},
  double d => {'doubleValue': d},
  String s => {'stringValue': s},
  DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
  _ => throw ArgumentError(v),
};

Map<String, Object?> _fields(Map<String, Object?> data) => {
  for (final e in data.entries) e.key: _value(e.value),
};

String _vehiclePath(String uid, String id) => 'users/$uid/vehicles/$id';

/// One set/update write as the SDK sends it: [data] fields, plus server
/// timestamps for [serverTime] fields.
Map<String, Object?> _setOp(
  String path,
  Map<String, Object?> data, {
  List<String> serverTime = const [],
  bool create = false,
  bool merge = false,
}) => {
  'update': {'name': '$_db/$path', 'fields': _fields(data)},
  if (merge) 'updateMask': {'fieldPaths': data.keys.toList()},
  if (serverTime.isNotEmpty)
    'updateTransforms': [
      for (final f in serverTime)
        {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'},
    ],
  if (create) 'currentDocument': {'exists': false},
};

Map<String, Object?> _deleteOp(String path) => {'delete': '$_db/$path'};

/// Commits [writes] atomically (one batch / transaction commit).
Future<_Response> _commit(
  List<Map<String, Object?>> writes, {
  required String auth,
}) => _request('POST', '$_db:commit', auth: auth, body: {'writes': writes});

/// Commits one write the way the SDK does.
Future<_Response> _write(
  String path,
  Map<String, Object?> data, {
  required String auth,
  List<String> serverTime = const [],
  bool create = false,
  bool merge = false,
}) => _commit([
  _setOp(path, data, serverTime: serverTime, create: create, merge: merge),
], auth: auth);

/// Writes [count] documents [prefix]0 … with admin access (test setup).
Future<List<String>> _seedMany(
  String collectionPath,
  String prefix,
  int count,
  Map<String, Object?> Function(int i) data,
) async {
  final paths = [for (var i = 0; i < count; i++) '$collectionPath/$prefix$i'];
  for (var start = 0; start < count; start += 400) {
    final chunk = paths.sublist(start, min(start + 400, count));
    final r = await _commit([
      for (final (j, path) in chunk.indexed) _setOp(path, data(start + j)),
    ], auth: _admin);
    expect(r.ok, isTrue, reason: r.body);
  }
  return paths;
}

Future<_Response> _delete(String path, {required String auth}) => _request(
  'POST',
  '$_db:commit',
  auth: auth,
  body: {
    'writes': [
      {'delete': '$_db/$path'},
    ],
  },
);

Future<_Response> _get(String path, {String? auth}) =>
    _request('GET', '$_db/$path', auth: auth);

Map<String, Object?> _vehicle({
  String ownerId = 'alice',
  String type = 'petrol',
}) => {
  'ownerId': ownerId,
  'make': 'Toyota',
  'model': 'Corolla',
  'year': 2020,
  'licensePlate': null,
  'odometerKm': null,
  'fuelType': type,
  'powertrain': type == 'hybrid' || type == 'plugInHybrid'
      ? 'electricPetrol'
      : null,
  'batteryCapacityKwh': null,
  'insuranceExpiry': null,
  'licenseExpiry': null,
  'imagePath': null,
  'status': 'active',
};

/// Creates a vehicle as the app does (server timestamps).
Future<_Response> _create(
  String uid,
  String id,
  Map<String, Object?> data, {
  String? auth,
}) => _write(
  _vehiclePath(uid, id),
  data,
  auth: auth ?? _token(uid),
  serverTime: const ['createdAt', 'updatedAt'],
  create: true,
);

/// Updates fields as the app does (merge, updatedAt = server time).
Future<_Response> _update(
  String uid,
  String id,
  Map<String, Object?> changes, {
  String? auth,
}) => _write(
  _vehiclePath(uid, id),
  changes,
  auth: auth ?? _token(uid),
  serverTime: const ['updatedAt'],
  merge: true,
);

// ------------------------------------------------- security review fixes

const _file = 'AbCdEfGhIjKlMnOpQrSt';

/// The UTC calendar date [days] from now, as YYYY-MM-DD.
String _utcDay(int days) {
  final d = DateTime.now().toUtc().add(Duration(days: days));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

Map<String, Object?> _maintenanceDoc({
  String uid = 'alice',
  required String vehicleId,
  String type = 'periodicService',
  String date = '2026-11-02',
  String? path,
  String? attachmentType,
}) => {
  'ownerId': uid,
  'vehicleId': vehicleId,
  'type': type,
  'date': date,
  'odometerKm': null,
  'description': null,
  'costAgorot': 45000,
  'source': 'manual',
  'attachmentPath': path,
  'attachmentType': attachmentType,
  'attachmentSize': path == null ? null : 1000,
  'attachmentName': null,
};

Map<String, Object?> _fuelDoc({
  required String vehicleId,
  String date = '2026-11-02',
}) => {
  'ownerId': 'alice',
  'vehicleId': vehicleId,
  'date': date,
  'time': '08:15',
  'liters': 40.5,
  'amountAgorot': 28000,
  'odometerKm': 52000,
  'fullTank': true,
  'odometerDecreaseConfirmed': false,
};

Map<String, Object?> _chargingDoc({
  required String vehicleId,
  String date = '2026-11-02',
}) => {
  'ownerId': 'alice',
  'vehicleId': vehicleId,
  'date': date,
  'time': '08:15',
  'energyKwh': 40.5,
  'location': 'publicStation',
  'amountAgorot': 6000,
  'tariffPerKwh': null,
  'odometerKm': 52000,
  'batteryBefore': 20,
  'batteryAfter': 80,
  'odometerDecreaseConfirmed': false,
};

Map<String, Object?> _expenseDoc({
  required String vehicleId,
  String date = '2026-11-02',
  String? note,
}) => {
  'ownerId': 'alice',
  'vehicleId': vehicleId,
  'amountAgorot': 1000,
  'date': date,
  'category': 'other',
  'note': note,
  'currency': 'ILS',
};

Map<String, Object?> _reminderDoc({
  required String vehicleId,
  required String sourceId,
  String dueDate = '2027-05-02',
}) => {
  'ownerId': 'alice',
  'vehicleId': vehicleId,
  'type': 'nextService',
  'dueDate': dueDate,
  'status': 'active',
  'sourceType': 'maintenance',
  'sourceId': sourceId,
};

Map<String, Object?> _newOp(String path, Map<String, Object?> data) => _setOp(
  path,
  data,
  serverTime: const ['createdAt', 'updatedAt'],
  create: true,
);

Map<String, Object?> _updateOp(String path, Map<String, Object?> changes) =>
    _setOp(path, changes, serverTime: const ['updatedAt'], merge: true);

/// Sets the vehicle's status as the app does (status + updatedAt only).
Future<void> _setStatus(String uid, String vehicleId, String status) async {
  final r = await _update(uid, vehicleId, {'status': status});
  expect(r.ok, isTrue, reason: r.body);
}

void main() {
  final alice = _token('alice');
  final bob = _token('bob');

  setUpAll(() async {
    try {
      await _get(_vehiclePath('x', 'y'), auth: _admin);
    } on SocketException {
      fail(
        'Firestore Emulator not reachable at $_host. Start it with: '
        'firebase emulators:start --only firestore --project $_project',
      );
    }
  });

  setUp(() async {
    final r = await _request(
      'DELETE',
      '../emulator/v1/projects/$_project/databases/(default)/documents',
    );
    expect(r.status, 200, reason: r.body);
  });

  group('ownership (GAR-FR-10, GAR-AC-09)', () {
    test('the owner can create and read their vehicle', () async {
      expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
      expect((await _get(_vehiclePath('alice', 'v1'), auth: alice)).ok, isTrue);
    });

    test('another user cannot read, list, change or delete it', () async {
      await _create('alice', 'v1', _vehicle());
      expect((await _get(_vehiclePath('alice', 'v1'), auth: bob)).status, 403);
      expect(
        (await _get('users/alice/vehicles', auth: bob)).status,
        403,
        reason: 'listing another user\'s vehicles',
      );
      expect(
        (await _update('alice', 'v1', {'make': 'X'}, auth: bob)).status,
        403,
      );
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: bob)).status,
        403,
      );
    });

    test('a signed-out visitor cannot read anything', () async {
      await _create('alice', 'v1', _vehicle());
      expect((await _get(_vehiclePath('alice', 'v1'))).status, 403);
      expect((await _get('users/alice/vehicles')).status, 403);
    });

    test('nobody can create a vehicle for someone else', () async {
      expect((await _create('alice', 'v1', _vehicle(), auth: bob)).status, 403);
      // Own path, but claiming another owner.
      expect(
        (await _create('bob', 'v1', _vehicle(ownerId: 'alice'))).status,
        403,
      );
    });
  });

  group('validation on create (GAR-FR-01/02/06, GAR §9.1)', () {
    test('only make, model, year and vehicle type are required', () async {
      final minimal = {
        'ownerId': 'alice',
        'make': 'Kia',
        'model': 'Niro',
        'year': 2022,
        'fuelType': 'petrol',
        'status': 'active',
      };
      expect((await _create('alice', 'v1', minimal)).ok, isTrue);
    });

    test('accepts every optional field with valid values', () async {
      final full = {
        ..._vehicle(),
        'licensePlate': '123-45-678',
        'odometerKm': 0,
        'fuelType': 'electric',
        'batteryCapacityKwh': 77.4,
        'insuranceExpiry': '2027-12-31',
        'licenseExpiry': '2026-01-01',
        'imagePath': 'users/alice/vehicles/v1/image/AbCdEfGhIjKlMnOpQrSt.jpg',
      };
      final r = await _create('alice', 'v1', full);
      expect(r.ok, isTrue, reason: r.body);
    });

    final invalid = <String, Map<String, Object?>>{
      'missing make': {..._vehicle()}..remove('make'),
      'blank model': {..._vehicle(), 'model': '   '},
      'year as text': {..._vehicle(), 'year': '2020'},
      'three-digit year': {..._vehicle(), 'year': 999},
      'negative odometer (AC-05)': {..._vehicle(), 'odometerKm': -1},
      'fractional odometer': {..._vehicle(), 'odometerKm': 1.5},
      'missing vehicle type': {..._vehicle()}..remove('fuelType'),
      'empty vehicle type': {..._vehicle(), 'fuelType': null},
      'unknown vehicle type': {..._vehicle(), 'fuelType': 'lpg'},
      'bad date': {..._vehicle(), 'insuranceExpiry': '31/12/2027'},
      'image URL instead of a path': {
        ..._vehicle(),
        'imagePath': 'https://example.com/car.jpg',
      },
      'image in another vehicle folder': {
        ..._vehicle(),
        'imagePath':
            'users/alice/vehicles/other/image/AbCdEfGhIjKlMnOpQrSt.jpg',
      },
      'unknown field': {..._vehicle(), 'isAdmin': true},
      'created as archived': {..._vehicle(), 'status': 'archived'},
      'plate too long': {..._vehicle(), 'licensePlate': 'x' * 21},
      'make too long': {..._vehicle(), 'make': 'x' * 51},
    };
    for (final MapEntry(key: name, value: data) in invalid.entries) {
      test('rejects: $name', () async {
        expect((await _create('alice', 'v1', data)).status, 403);
      });
    }

    test('a powertrain exactly for both hybrid types (GAR-AC-14)', () async {
      const types = ['petrol', 'diesel', 'hybrid', 'plugInHybrid', 'electric'];
      for (final type in types) {
        final hybrid = type == 'hybrid' || type == 'plugInHybrid';
        for (final powertrain in [
          null,
          'electricPetrol',
          'electricDiesel',
          'electric',
        ]) {
          final allowed = hybrid
              ? powertrain == 'electricPetrol' || powertrain == 'electricDiesel'
              : powertrain == null;
          final r = await _create('alice', '$type-$powertrain', {
            ..._vehicle(),
            'fuelType': type,
            'powertrain': powertrain,
          });
          expect(r.status, allowed ? 200 : 403, reason: '$type, $powertrain');
        }
      }
    });

    test('a battery capacity only for electric, above 0 up to 1,000 kWh '
        '(GAR-FR-01)', () async {
      var i = 0;
      Future<int> create(String type, Object? battery) async =>
          (await _create('alice', 'b${i++}', {
            ..._vehicle(),
            'fuelType': type,
            'powertrain': type.toLowerCase().contains('hybrid')
                ? 'electricPetrol'
                : null,
            'batteryCapacityKwh': battery,
          })).status;

      for (final ok in <Object?>[null, 0.01, 60, 77.4, 1000]) {
        expect(await create('electric', ok), 200, reason: '$ok');
      }
      for (final bad in <Object>[0, -1, 1000.01, '60', true]) {
        expect(await create('electric', bad), 403, reason: '$bad');
      }
      for (final type in ['petrol', 'diesel', 'hybrid', 'plugInHybrid']) {
        expect(await create(type, 60), 403, reason: type);
      }
    });

    test('rejects client-chosen timestamps', () async {
      final r = await _write(
        _vehiclePath('alice', 'v1'),
        {
          ..._vehicle(),
          'createdAt': DateTime(2020),
          'updatedAt': DateTime(2020),
        },
        auth: alice,
        create: true,
      );
      expect(r.status, 403);
    });
  });

  group('status transitions (GAR-FR-08, GAR-FR-09)', () {
    setUp(() async {
      expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
    });

    test('an active vehicle can be edited', () async {
      expect(
        (await _update('alice', 'v1', {'model': 'Yaris', 'odometerKm': 10})).ok,
        isTrue,
      );
    });

    test('the type can change, but only to a complete one '
        '(GAR-FR-06/13)', () async {
      Future<int> change(Map<String, Object?> fields) async =>
          (await _update('alice', 'v1', fields)).status;
      expect(await change({'fuelType': null}), 403);
      expect(await change({'fuelType': 'hybrid'}), 403);
      expect(
        await change({'fuelType': 'hybrid', 'powertrain': 'electricDiesel'}),
        200,
      );
      expect(await change({'powertrain': null}), 403);
      expect(await change({'fuelType': 'electric'}), 403);
      expect(
        await change({
          'fuelType': 'electric',
          'powertrain': null,
          'batteryCapacityKwh': 60,
        }),
        200,
      );
      expect(await change({'fuelType': 'petrol'}), 403);
      expect(
        await change({'fuelType': 'petrol', 'batteryCapacityKwh': null}),
        200,
      );
    });

    test('GAR-AC-15: changing the type keeps the refuels', () async {
      const refuel = 'users/alice/vehicles/v1/fuel/f1';
      expect((await _write(refuel, {'note': 'x'}, auth: _admin)).ok, isTrue);
      expect(
        (await _update('alice', 'v1', {'fuelType': 'electric'})).ok,
        isTrue,
      );
      expect((await _get(refuel, auth: _token('alice'))).ok, isTrue);
    });

    test('createdAt cannot change', () async {
      final r = await _write(
        _vehiclePath('alice', 'v1'),
        {'createdAt': DateTime(2020)},
        auth: alice,
        serverTime: const ['updatedAt'],
        merge: true,
      );
      expect(r.status, 403);
    });

    test('archiving changes only the status', () async {
      expect(
        (await _update('alice', 'v1', {
          'status': 'archived',
          'make': 'Other',
        })).status,
        403,
      );
      expect((await _update('alice', 'v1', {'status': 'archived'})).ok, isTrue);
    });

    test('an archived vehicle is read-only and cannot be restored', () async {
      await _update('alice', 'v1', {'status': 'archived'});
      expect((await _update('alice', 'v1', {'make': 'X'})).status, 403);
      expect((await _update('alice', 'v1', {'odometerKm': 5})).status, 403);
      expect((await _update('alice', 'v1', {'status': 'active'})).status, 403);
      expect((await _get(_vehiclePath('alice', 'v1'), auth: alice)).ok, isTrue);
    });

    test('a vehicle is removed only after it was marked as deleted', () async {
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).status,
        403,
      );
      expect((await _update('alice', 'v1', {'status': 'deleted'})).ok, isTrue);
      expect((await _update('alice', 'v1', {'status': 'active'})).status, 403);
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
        isTrue,
      );
    });

    test('deleting a vehicle that is already gone succeeds for the owner '
        'only (two devices finishing one deletion)', () async {
      await _update('alice', 'v1', {'status': 'deleted'});
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: bob)).status,
        403,
      );
    });

    test('an archived vehicle can be deleted permanently', () async {
      await _update('alice', 'v1', {'status': 'archived'});
      expect((await _update('alice', 'v1', {'status': 'deleted'})).ok, isTrue);
      expect(
        (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
        isTrue,
      );
    });
  });

  group('vehicle sub-data (cascade deletion contract)', () {
    const child = 'users/alice/vehicles/v1/maintenance/m1';

    setUp(() async {
      await _create('alice', 'v1', _vehicle());
      // Seeded with admin access: the document is not a valid record.
      final r = await _write(child, {'note': 'x'}, auth: _admin);
      expect(r.ok, isTrue, reason: r.body);
    });

    test(
      'the owner can read and delete it, but not create arbitrary data',
      () async {
        expect((await _get(child, auth: alice)).ok, isTrue);
        expect(
          (await _write('users/alice/vehicles/v1/maintenance/m2', {
            'note': 'y',
          }, auth: alice)).status,
          403,
        );
        expect((await _delete(child, auth: alice)).ok, isTrue);
      },
    );

    test('another user cannot read or delete it', () async {
      expect((await _get(child, auth: bob)).status, 403);
      expect((await _delete(child, auth: bob)).status, 403);
    });
  });

  group('vehicle records (Maintenance, Fuel, Expenses, reminder)', () {
    const base = 'users/alice/vehicles/v1';

    Map<String, Object?> maintenance({
      String type = 'periodicService',
      Object? cost = 45000,
      String? path,
      String? attachmentType,
      int? size,
      String source = 'manual',
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'type': type,
      'date': '2026-11-02',
      'odometerKm': 52000,
      'description': 'Oil and filters',
      'costAgorot': cost,
      'source': source,
      'attachmentPath': path,
      'attachmentType': attachmentType,
      'attachmentSize': size,
      'attachmentName': path == null ? null : 'invoice.pdf',
    };

    Map<String, Object?> fuel({
      Object? liters = 40.5,
      int amount = 28000,
      int odometer = 52000,
      Object? time = '08:15',
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'date': '2026-11-02',
      'time': time,
      'liters': liters,
      'amountAgorot': amount,
      'odometerKm': odometer,
      'fullTank': true,
      'odometerDecreaseConfirmed': false,
    };

    Map<String, Object?> expense({
      int amount = 120000,
      String category = 'insurance',
      String? note = 'Annual policy',
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'amountAgorot': amount,
      'date': '2026-11-02',
      'category': category,
      'note': note,
      'currency': 'ILS',
    };

    Future<_Response> create(
      String path,
      Map<String, Object?> data, {
      String? auth,
    }) => _write(
      '$base/$path',
      data,
      auth: auth ?? alice,
      serverTime: const ['createdAt', 'updatedAt'],
      create: true,
    );

    Future<_Response> update(String path, Map<String, Object?> changes) =>
        _write(
          '$base/$path',
          changes,
          auth: alice,
          serverTime: const ['updatedAt'],
          merge: true,
        );

    setUp(() async {
      expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
    });

    test('the owner adds, edits and deletes valid records', () async {
      expect((await create('maintenance/m1', maintenance())).ok, isTrue);
      expect((await create('fuel/f1', fuel())).ok, isTrue);
      expect((await create('fuel/f2', fuel(liters: 40))).ok, isTrue);
      expect((await create('fuel/f3', fuel(time: '00:00'))).ok, isTrue);
      expect((await create('fuel/f4', fuel(time: '23:59'))).ok, isTrue);
      expect((await update('fuel/f2', {'time': '17:45'})).ok, isTrue);
      expect((await update('fuel/f2', {'time': null})).status, 403);
      expect((await create('expenses/e1', expense())).ok, isTrue);
      expect(
        (await create(
          'expenses/e2',
          expense(note: null, category: 'other'),
        )).ok,
        isTrue,
      );
      expect(
        (await update('maintenance/m1', {'costAgorot': 50000})).ok,
        isTrue,
      );
      expect((await update('fuel/f1', {'fullTank': false})).ok, isTrue);
      expect((await update('expenses/e1', {'amountAgorot': 99})).ok, isTrue);
      expect((await _delete('$base/fuel/f1', auth: alice)).ok, isTrue);
    });

    test('a maintenance attachment must be in the record\'s folder', () async {
      const good = '$base/maintenance/m1/abcdefghijABCDEFGHIJ.pdf';
      expect(
        (await create(
          'maintenance/m1',
          maintenance(path: good, attachmentType: 'pdf', size: 1000),
        )).ok,
        isTrue,
      );
      for (final (path, type, size) in [
        ('$base/maintenance/other/abcdefghijABCDEFGHIJ.pdf', 'pdf', 1000),
        ('$base/maintenance/m2/abcdefghijABCDEFGHIJ.jpg', 'pdf', 1000),
        ('https://example.com/x.pdf', 'pdf', 1000),
        ('$base/maintenance/m2/abcdefghijABCDEFGHIJ.pdf', 'pdf', 10485761),
        ('$base/maintenance/m2/abcdefghijABCDEFGHIJ.gif', 'gif', 1000),
      ]) {
        expect(
          (await create(
            'maintenance/m2',
            maintenance(path: path, attachmentType: type, size: size),
          )).status,
          403,
          reason: '$path $type $size',
        );
      }
    });

    test('invalid values are rejected', () async {
      expect(
        (await create('maintenance/m1', maintenance(type: 'wash'))).status,
        403,
      );
      expect(
        (await create('maintenance/m1', maintenance(cost: -1))).status,
        403,
      );
      expect(
        (await create('maintenance/m1', maintenance(source: 'invoice'))).status,
        403,
        reason: 'the form only creates manual records',
      );
      expect((await create('fuel/f1', fuel(liters: 0))).status, 403);
      expect((await create('fuel/f1', fuel(amount: 0))).status, 403);
      expect((await create('fuel/f1', fuel(odometer: -5))).status, 403);
      // FUEL §9.1: the refuel time is required, as `HH:MM`.
      for (final time in [null, '', '24:00', '8:15', '08:60', 815]) {
        expect(
          (await create('fuel/f1', fuel(time: time))).status,
          403,
          reason: 'time $time',
        );
      }
      expect(
        (await create('fuel/f1', {...fuel()}..remove('time'))).status,
        403,
        reason: 'no time',
      );
      expect((await create('expenses/e1', expense(amount: 0))).status, 403);
      expect(
        (await create('expenses/e1', expense(category: 'parking'))).status,
        403,
      );
      expect(
        (await create('expenses/e1', {...expense(), 'extra': 1})).status,
        403,
      );
    });

    test('ownership, ids and timestamps cannot be forged', () async {
      expect((await create('expenses/e1', expense(), auth: bob)).status, 403);
      expect(
        (await create('expenses/e1', {...expense(), 'ownerId': 'bob'})).status,
        403,
      );
      expect(
        (await create('expenses/e1', {...expense(), 'vehicleId': 'v2'})).status,
        403,
      );
      expect((await create('expenses/e1', expense())).ok, isTrue);
      expect((await update('expenses/e1', {'vehicleId': 'v2'})).status, 403);
      expect(
        (await _write(
          '$base/expenses/e1',
          {'amountAgorot': 5},
          auth: alice,
          merge: true,
        )).status,
        403,
        reason: 'updatedAt must be the server time',
      );
      expect((await _get('$base/expenses/e1', auth: bob)).status, 403);
    });

    test('records of an archived or missing vehicle cannot change', () async {
      expect((await create('fuel/f1', fuel())).ok, isTrue);
      expect((await _update('alice', 'v1', {'status': 'archived'})).ok, isTrue);
      expect((await create('fuel/f2', fuel())).status, 403);
      expect((await update('fuel/f1', {'fullTank': false})).status, 403);
      expect(
        (await _write(
          'users/alice/vehicles/none/fuel/f1',
          {...fuel(), 'vehicleId': 'none'},
          auth: alice,
          serverTime: const ['createdAt', 'updatedAt'],
          create: true,
        )).status,
        403,
      );
      // Archived records are read-only: readable, not deletable.
      expect((await _get('$base/fuel/f1', auth: alice)).ok, isTrue);
      expect((await _delete('$base/fuel/f1', auth: alice)).status, 403);
    });

    group('charging (FUEL-FR-11 … 16)', () {
      setUp(() async {
        for (final (id, type) in [
          ('ev', 'electric'),
          ('phev', 'plugInHybrid'),
          ('hybrid', 'hybrid'),
          ('diesel', 'diesel'),
        ]) {
          expect((await _create('alice', id, _vehicle(type: type))).ok, isTrue);
        }
      });

      Future<_Response> charge(
        String vehicleId, {
        String id = 'c1',
        Map<String, Object?> changes = const {},
        String? auth,
      }) => _write(
        'users/alice/vehicles/$vehicleId/charging/$id',
        {..._chargingDoc(vehicleId: vehicleId), ...changes},
        auth: auth ?? alice,
        serverTime: const ['createdAt', 'updatedAt'],
        create: true,
      );

      Future<_Response> edit(String vehicleId, Map<String, Object?> changes) =>
          _write(
            'users/alice/vehicles/$vehicleId/charging/c1',
            changes,
            auth: alice,
            serverTime: const ['updatedAt'],
            merge: true,
          );

      test('AC-11: only electric and plug-in vehicles get charges, and every '
          'type but electric gets refuels', () async {
        for (final (id, charges, refuels) in [
          ('ev', true, false),
          ('phev', true, true),
          ('hybrid', false, true),
          ('diesel', false, true),
          ('v1', false, true),
        ]) {
          expect((await charge(id)).ok, charges, reason: 'charge $id');
          final r = await _commit([
            _newOp('users/alice/vehicles/$id/fuel/f1', _fuelDoc(vehicleId: id)),
          ], auth: alice);
          expect(r.ok, refuels, reason: 'refuel $id');
        }
      });

      test('GAR-AC-15: after a type change old charges can be edited and '
          'deleted, new ones are refused', () async {
        expect((await charge('ev')).ok, isTrue);
        final r = await _update('alice', 'ev', {'fuelType': 'petrol'});
        expect(r.ok, isTrue, reason: r.body);
        expect((await charge('ev', id: 'c2')).status, 403);
        expect((await edit('ev', {'odometerKm': 52001})).ok, isTrue);
        expect(
          (await _delete(
            'users/alice/vehicles/ev/charging/c1',
            auth: alice,
          )).ok,
          isTrue,
        );
      });

      test('AC-15: free charging and the limits are accepted', () async {
        for (final (i, changes) in const <Map<String, Object?>>[
          {'amountAgorot': 0},
          {'energyKwh': 40},
          {'energyKwh': 1000},
          {'batteryBefore': 0, 'batteryAfter': 100},
          {'time': '00:00'},
          {'time': '23:59'},
          {'location': 'other'},
          {'odometerDecreaseConfirmed': true},
        ].indexed) {
          final r = await charge('ev', id: 'c$i', changes: changes);
          expect(r.ok, isTrue, reason: '$changes ${r.body}');
        }
      });

      test('FR-13: invalid values are rejected', () async {
        for (final changes in const <Map<String, Object?>>[
          {'energyKwh': 0},
          {'energyKwh': -1},
          {'energyKwh': 1000.5},
          {'energyKwh': '40'},
          {'amountAgorot': -1},
          {'amountAgorot': 60.5},
          {'batteryBefore': 80},
          {'batteryBefore': 81},
          {'batteryBefore': -1},
          {'batteryAfter': 101},
          {'batteryAfter': null},
          {'odometerKm': -1},
          {'odometerKm': null},
          {'location': 'work'},
          {'location': null},
          {'time': '24:00'},
          {'time': '8:15'},
          {'time': '08:60'},
          {'time': null},
          {'odometerDecreaseConfirmed': null},
          {'extra': 1},
        ]) {
          expect(
            (await charge('ev', changes: changes)).status,
            403,
            reason: '$changes',
          );
        }
      });

      test(
        'a tariff belongs to home charging and must match the cost',
        () async {
          // 40.5 kWh x 0.6402 = 25.93
          const home = {
            'location': 'home',
            'tariffPerKwh': 6402,
            'amountAgorot': 2593,
          };
          expect((await charge('ev', changes: home)).ok, isTrue);
          expect(
            (await charge(
              'ev',
              id: 'c2',
              changes: {...home, 'tariffPerKwh': null, 'amountAgorot': 3000},
            )).ok,
            isTrue,
            reason: 'an entered amount',
          );
          for (final wrong in const <Map<String, Object?>>[
            {'location': 'publicStation'},
            {'amountAgorot': 2600},
            {'tariffPerKwh': 0},
            {'tariffPerKwh': 100001},
            {'tariffPerKwh': 0.6402},
          ]) {
            expect(
              (await charge(
                'ev',
                id: 'c3',
                changes: {...home, ...wrong},
              )).status,
              403,
              reason: '$wrong',
            );
          }
          // Editing cannot break the match either.
          expect((await edit('ev', {'energyKwh': 80})).status, 403);
          expect(
            (await edit('ev', {'energyKwh': 81, 'amountAgorot': 5186})).ok,
            isTrue,
          );
        },
      );

      test('only the owner; not for an archived vehicle', () async {
        expect((await charge('ev', auth: bob)).status, 403);
        expect((await charge('ev', changes: {'ownerId': 'bob'})).status, 403);
        expect((await charge('ev')).ok, isTrue);
        const path = 'users/alice/vehicles/ev/charging/c1';
        expect((await _get(path, auth: bob)).status, 403);
        expect((await _delete(path, auth: bob)).status, 403);
        await _setStatus('alice', 'ev', 'archived');
        expect((await charge('ev', id: 'c2')).status, 403);
        expect((await edit('ev', {'odometerKm': 1})).status, 403);
        expect((await _delete(path, auth: alice)).status, 403);
        expect((await _get(path, auth: alice)).ok, isTrue);
      });
    });

    test('FR-039: the home tariff is a whole number in range, kept by its '
        'owner and independent of the consent', () async {
      Future<_Response> tariff(Object? value, {String? auth}) => _write(
        'users/alice',
        {'homeTariffPerKwh': value},
        auth: auth ?? alice,
        merge: true,
      );
      expect((await tariff(6402)).ok, isTrue);
      expect((await tariff(6402, auth: bob)).status, 403);
      for (final wrong in [0, -1, 100001, 0.64, '6402', null]) {
        expect((await tariff(wrong)).status, 403, reason: '$wrong');
      }
      // Consent and tariff live in one document.
      expect(
        (await _write(
          'users/alice',
          {'invoiceAiConsent': true},
          auth: alice,
          serverTime: const ['invoiceAiConsentAt'],
          merge: true,
        )).ok,
        isTrue,
      );
      expect((await tariff(7000)).ok, isTrue);
      final stored = (await _get('users/alice', auth: alice)).body;
      expect(stored, contains('invoiceAiConsentAt'));
      expect(stored, contains('7000'));
      // Removing it, as the app does.
      final removed = await _commit([
        {
          'update': {'name': '$_db/users/alice', 'fields': <String, Object?>{}},
          'updateMask': {
            'fieldPaths': ['homeTariffPerKwh'],
          },
        },
      ], auth: alice);
      expect(removed.ok, isTrue, reason: removed.body);
      expect(
        (await _get('users/alice', auth: alice)).body,
        isNot(contains('homeTariffPerKwh')),
      );
    });

    test('next-service reminder: only the accepted suggestion', () async {
      Map<String, Object?> reminder({String sourceId = 'm1'}) => {
        'ownerId': 'alice',
        'vehicleId': 'v1',
        'type': 'nextService',
        'dueDate': '2027-05-02',
        'status': 'active',
        'sourceType': 'maintenance',
        'sourceId': sourceId,
      };
      // The reminder references an existing periodic service.
      expect((await create('maintenance/m1', maintenance())).ok, isTrue);
      expect((await create('reminders/nextService_m1', reminder())).ok, isTrue);
      expect(
        (await update('reminders/nextService_m1', {
          'dueDate': '2027-06-01',
        })).ok,
        isTrue,
      );
      expect(
        (await create('reminders/nextService_m2', reminder())).status,
        403,
        reason: 'id must match the source record',
      );
      expect(
        (await create('reminders/r1', {
          ...reminder(),
          'type': 'insurance',
        })).status,
        403,
      );
    });
  });

  group('fix 1: file paths are checked segment by segment', () {
    Future<_Response> vehicleWithImage(String id, String imagePath) =>
        _create('alice', id, {..._vehicle(), 'imagePath': imagePath});

    test(
      'regex characters in a vehicle id cannot widen the image check',
      () async {
        // With the old regex rules, the id "x|.*" turned the pattern into an
        // alternation that accepted any user's image.
        for (final (id, path) in [
          ('x|.*', 'users/bob/vehicles/v1/image/$_file.jpg'),
          ('x|.*', 'users/alice/vehicles/other/image/$_file.jpg'),
          ('v.1', 'users/alice/vehicles/vX1/image/$_file.jpg'),
          ('v*', 'users/alice/vehicles/vvvv/image/$_file.jpg'),
          ('v*', 'users/alice/vehicles//image/$_file.jpg'),
          ('v1', 'users/alice/vehicles/v1/image/x/$_file.jpg'),
          ('v1', 'users/alice/vehicles/v1/image/$_file.gif'),
          ('v1', 'users/alice/vehicles/v1/image/$_file.pdf'),
          ('v1', 'users/alice/vehicles/v1/image/short.jpg'),
          ('v1', 'users/alice/vehicles/v1/image/$_file.jpg.png'),
          ('v1', '/users/alice/vehicles/v1/image/$_file.jpg'),
        ]) {
          expect(
            (await vehicleWithImage(id, path)).status,
            403,
            reason: '$id -> $path',
          );
        }
        // Each id accepts exactly its own folder.
        for (final id in ['x|.*', 'v.1', 'v*', 'v1']) {
          final r = await vehicleWithImage(
            id,
            'users/alice/vehicles/$id/image/$_file.png',
          );
          expect(r.ok, isTrue, reason: '$id ${r.body}');
        }
      },
    );

    test('a maintenance attachment must be in its own record folder', () async {
      for (final id in ['car.1', 'car|*', 'car2']) {
        expect((await _create('alice', id, _vehicle())).ok, isTrue);
      }
      Future<_Response> attach(
        String vehicleId,
        String recordId,
        String path, [
        String type = 'pdf',
      ]) => _commit([
        _newOp(
          'users/alice/vehicles/$vehicleId/maintenance/$recordId',
          _maintenanceDoc(
            vehicleId: vehicleId,
            path: path,
            attachmentType: type,
          ),
        ),
      ], auth: _token('alice'));

      for (final (vehicleId, recordId, path, type) in [
        // Another vehicle of the same user.
        (
          'car.1',
          'm1',
          'users/alice/vehicles/car2/maintenance/m1/$_file.pdf',
          'pdf',
        ),
        // "." in the vehicle id is not a wildcard.
        (
          'car.1',
          'm1',
          'users/alice/vehicles/carX1/maintenance/m1/$_file.pdf',
          'pdf',
        ),
        // "|" and "*" in the vehicle id.
        (
          'car|*',
          'm1',
          'users/alice/vehicles/car2/maintenance/m1/$_file.pdf',
          'pdf',
        ),
        (
          'car|*',
          'm1',
          'users/bob/vehicles/car2/maintenance/m1/$_file.pdf',
          'pdf',
        ),
        // Regex characters in the record id.
        (
          'car2',
          'm|.*',
          'users/alice/vehicles/car2/maintenance/other/$_file.pdf',
          'pdf',
        ),
        (
          'car2',
          'm*',
          'users/alice/vehicles/car2/maintenance/mmm/$_file.pdf',
          'pdf',
        ),
        (
          'car2',
          'm.1',
          'users/alice/vehicles/car2/maintenance/mX1/$_file.pdf',
          'pdf',
        ),
        // Another record of the same vehicle.
        (
          'car2',
          'm1',
          'users/alice/vehicles/car2/maintenance/m2/$_file.pdf',
          'pdf',
        ),
        // Wrong number of segments.
        (
          'car2',
          'm1',
          'users/alice/vehicles/car2/maintenance/m1/x/$_file.pdf',
          'pdf',
        ),
        (
          'car2',
          'm1',
          'users/alice/vehicles/car2/maintenance/$_file.pdf',
          'pdf',
        ),
        // Extension must match the stored type.
        (
          'car2',
          'm1',
          'users/alice/vehicles/car2/maintenance/m1/$_file.jpg',
          'pdf',
        ),
        (
          'car2',
          'm1',
          'users/alice/vehicles/car2/maintenance/m1/$_file.gif',
          'gif',
        ),
      ]) {
        expect(
          (await attach(vehicleId, recordId, path, type)).status,
          403,
          reason: '$vehicleId/$recordId -> $path ($type)',
        );
      }
      for (final (vehicleId, recordId) in [
        ('car.1', 'm.1'),
        ('car|*', 'm|.*'),
        ('car2', 'm*'),
      ]) {
        final r = await attach(
          vehicleId,
          recordId,
          'users/alice/vehicles/$vehicleId/maintenance/$recordId/$_file.jpg',
          'jpg',
        );
        expect(r.ok, isTrue, reason: '$vehicleId/$recordId ${r.body}');
      }
    });
  });

  group('fix 2: deleting records follows the vehicle status', () {
    final alice = _token('alice');
    const base = 'users/alice/vehicles/v1';
    final paths = [
      '$base/maintenance/m1',
      '$base/fuel/f1',
      '$base/expenses/e1',
      '$base/reminders/nextService_m1',
      '$base/charging/c1',
    ];

    setUp(() async {
      expect(
        (await _create('alice', 'v1', _vehicle(type: 'plugInHybrid'))).ok,
        isTrue,
      );
      final r = await _commit([
        _newOp(paths[0], _maintenanceDoc(vehicleId: 'v1')),
        _newOp(paths[1], _fuelDoc(vehicleId: 'v1')),
        _newOp(paths[2], _expenseDoc(vehicleId: 'v1')),
        _newOp(paths[3], _reminderDoc(vehicleId: 'v1', sourceId: 'm1')),
        _newOp(paths[4], _chargingDoc(vehicleId: 'v1')),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
    });

    test('active vehicle: the owner deletes records', () async {
      expect((await _delete(paths[1], auth: alice)).ok, isTrue);
      expect((await _delete(paths[4], auth: alice)).ok, isTrue);
      expect((await _delete(paths[2], auth: alice)).ok, isTrue);
      expect((await _delete(paths[3], auth: alice)).ok, isTrue);
      expect((await _delete(paths[0], auth: alice)).ok, isTrue);
    });

    test('archived vehicle: records are readable but not deletable', () async {
      await _setStatus('alice', 'v1', 'archived');
      for (final path in paths) {
        expect((await _get(path, auth: alice)).ok, isTrue, reason: path);
        expect((await _delete(path, auth: alice)).status, 403, reason: path);
      }
      expect(
        (await _commit([
          for (final p in paths) _deleteOp(p),
        ], auth: alice)).status,
        403,
      );
    });

    test(
      'vehicle marked as deleted, or gone: records can be removed',
      () async {
        await _setStatus('alice', 'v1', 'deleted');
        expect(
          (await _delete(paths[0], auth: alice)).ok,
          isTrue,
          reason: 'no reminder check during permanent deletion',
        );
        expect((await _delete(paths[1], auth: alice)).ok, isTrue);
        expect((await _delete(paths[4], auth: alice)).ok, isTrue);
        expect(
          (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
          isTrue,
        );
        // Leftovers of a vehicle that no longer exists can still be removed.
        expect((await _delete(paths[2], auth: alice)).ok, isTrue);
        expect((await _delete(paths[3], auth: alice)).ok, isTrue);
      },
    );

    test('signed out and other users cannot read or delete', () async {
      for (final path in paths) {
        expect((await _get(path)).status, 403, reason: path);
        expect((await _get(path, auth: _token('bob'))).status, 403);
        expect((await _delete(path, auth: _token('bob'))).status, 403);
        expect(
          (await _request(
            'POST',
            '$_db:commit',
            body: {
              'writes': [_deleteOp(path)],
            },
          )).status,
          403,
        );
      }
    });

    test('unknown sub-collections are denied', () async {
      final r = await _write('$base/notes/n1', {'x': 1}, auth: _admin);
      expect(r.ok, isTrue);
      expect((await _get('$base/notes/n1', auth: alice)).status, 403);
      expect((await _delete('$base/notes/n1', auth: alice)).status, 403);
      expect(
        (await _write('$base/notes/n2', {'x': 1}, auth: alice)).status,
        403,
      );
    });
  });

  group('fix 2: large deletion batches (permanent deletion)', () {
    final alice = _token('alice');
    const base = 'users/alice/vehicles/v1';

    setUp(() async {
      expect(
        (await _create('alice', 'v1', _vehicle(type: 'plugInHybrid'))).ok,
        isTrue,
      );
    });

    for (final (collection, prefix, doc) in [
      (
        'maintenance',
        'm',
        (int i) => {
          ..._maintenanceDoc(vehicleId: 'v1'),
          'createdAt': DateTime(2026),
          'updatedAt': DateTime(2026),
        },
      ),
      (
        'reminders',
        'nextService_m',
        (int i) => {
          ..._reminderDoc(vehicleId: 'v1', sourceId: 'm$i'),
          'createdAt': DateTime(2026),
          'updatedAt': DateTime(2026),
        },
      ),
      ('fuel', 'f', (int i) => _fuelDoc(vehicleId: 'v1')),
      ('charging', 'c', (int i) => _chargingDoc(vehicleId: 'v1')),
      ('expenses', 'e', (int i) => _expenseDoc(vehicleId: 'v1')),
    ]) {
      test(
        '$collection: 400 deletions in one batch (vehicle deleted)',
        () async {
          final paths = await _seedMany('$base/$collection', prefix, 500, doc);
          await _setStatus('alice', 'v1', 'deleted');
          // The app's batch size.
          final r400 = await _commit([
            for (final p in paths.take(400)) _deleteOp(p),
          ], auth: alice);
          expect(r400.ok, isTrue, reason: r400.body);
          // The rest, then the vehicle itself.
          final rest = await _commit([
            for (final p in paths.skip(400)) _deleteOp(p),
          ], auth: alice);
          expect(rest.ok, isTrue, reason: rest.body);
          expect(
            (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
            isTrue,
          );
        },
      );
    }

    test('500 deletions (Firestore maximum) across collections', () async {
      final paths = [
        ...await _seedMany(
          '$base/fuel',
          'f',
          250,
          (i) => _fuelDoc(vehicleId: 'v1'),
        ),
        ...await _seedMany(
          '$base/maintenance',
          'm',
          250,
          (i) => {
            ..._maintenanceDoc(vehicleId: 'v1'),
            'createdAt': DateTime(2026),
            'updatedAt': DateTime(2026),
          },
        ),
      ];
      await _setStatus('alice', 'v1', 'deleted');
      final r = await _commit([
        for (final p in paths) _deleteOp(p),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
    });

    test('400 deletions of an active vehicle\'s refuels', () async {
      final paths = await _seedMany(
        '$base/fuel',
        'f',
        400,
        (i) => _fuelDoc(vehicleId: 'v1'),
      );
      final r = await _commit([
        for (final p in paths) _deleteOp(p),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
    });

    test(
      'a large batch is still denied while the vehicle is archived',
      () async {
        final paths = await _seedMany(
          '$base/expenses',
          'e',
          400,
          (i) => _expenseDoc(vehicleId: 'v1'),
        );
        await _setStatus('alice', 'v1', 'archived');
        // A smaller denied batch is reported as permission denied.
        final r50 = await _commit([
          for (final p in paths.take(50)) _deleteOp(p),
        ], auth: alice);
        expect(r50.status, 403, reason: r50.body);
        // For 400 denied deletions the emulator fails while building the
        // error response ("http2 exception", 500) instead of returning 403.
        // What matters is that the commit is rejected and nothing is gone.
        final r400 = await _commit([
          for (final p in paths) _deleteOp(p),
        ], auth: alice);
        expect(r400.ok, isFalse, reason: r400.body);
        for (final p in [paths.first, paths[199], paths.last]) {
          expect((await _get(p, auth: alice)).ok, isTrue, reason: p);
        }
      },
    );
  });

  group('fix 4: calendar dates', () {
    final alice = _token('alice');
    const base = 'users/alice/vehicles/v1';

    setUp(() async {
      expect(
        (await _create('alice', 'v1', _vehicle(type: 'plugInHybrid'))).ok,
        isTrue,
      );
    });

    const impossible = [
      '2026-02-31',
      '2026-02-29',
      '2025-02-29',
      '1900-02-29',
      '2026-04-31',
      '2026-06-31',
      '2026-09-31',
      '2026-11-31',
      '2026-13-01',
      '2026-00-10',
      '2026-01-00',
      '2026-01-32',
      '0000-01-01',
      '1899-12-31',
      '2026-1-01',
      '26-01-01',
      '2026/01/01',
      '',
    ];
    const valid = [
      '2024-02-29',
      '2000-02-29',
      '1900-01-01',
      '2025-12-31',
      '2026-01-31',
      '2025-04-30',
      '2025-02-28',
    ];

    test('impossible dates are rejected for every record type', () async {
      var n = 0;
      for (final date in impossible) {
        for (final (collection, data) in [
          ('maintenance', _maintenanceDoc(vehicleId: 'v1', date: date)),
          ('fuel', _fuelDoc(vehicleId: 'v1', date: date)),
          ('charging', _chargingDoc(vehicleId: 'v1', date: date)),
          ('expenses', _expenseDoc(vehicleId: 'v1', date: date)),
        ]) {
          final r = await _commit([
            _newOp('$base/$collection/x${n++}', data),
          ], auth: alice);
          expect(r.status, 403, reason: '$collection $date');
        }
      }
    });

    test('valid past dates, leap days and month ends are accepted', () async {
      var n = 0;
      for (final date in valid) {
        for (final (collection, data) in [
          ('maintenance', _maintenanceDoc(vehicleId: 'v1', date: date)),
          ('fuel', _fuelDoc(vehicleId: 'v1', date: date)),
          ('charging', _chargingDoc(vehicleId: 'v1', date: date)),
          ('expenses', _expenseDoc(vehicleId: 'v1', date: date)),
        ]) {
          final r = await _commit([
            _newOp('$base/$collection/y${n++}', data),
          ], auth: alice);
          expect(r.ok, isTrue, reason: '$collection $date ${r.body}');
        }
      }
    });

    test('maintenance, refuels and charges cannot be in the future; expenses '
        'can', () async {
      final today = _utcDay(0);
      final future = _utcDay(2);
      expect(
        (await _commit([
          _newOp(
            '$base/maintenance/t',
            _maintenanceDoc(vehicleId: 'v1', date: today),
          ),
        ], auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _commit([
          _newOp('$base/fuel/t', _fuelDoc(vehicleId: 'v1', date: today)),
        ], auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/maintenance/f',
            _maintenanceDoc(vehicleId: 'v1', date: future),
          ),
        ], auth: alice)).status,
        403,
      );
      expect(
        (await _commit([
          _newOp('$base/fuel/f', _fuelDoc(vehicleId: 'v1', date: future)),
        ], auth: alice)).status,
        403,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/charging/f',
            _chargingDoc(vehicleId: 'v1', date: future),
          ),
        ], auth: alice)).status,
        403,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/charging/t',
            _chargingDoc(vehicleId: 'v1', date: today),
          ),
        ], auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/fuel/far',
            _fuelDoc(vehicleId: 'v1', date: '2099-01-01'),
          ),
        ], auth: alice)).status,
        403,
      );
      // An edit cannot move a record into the future either.
      expect(
        (await _commit([
          _updateOp('$base/fuel/t', {'date': future}),
        ], auth: alice)).status,
        403,
      );
      // Expenses: no future restriction in the Expenses PRD.
      expect(
        (await _commit([
          _newOp(
            '$base/expenses/f',
            _expenseDoc(vehicleId: 'v1', date: future),
          ),
        ], auth: alice)).ok,
        isTrue,
      );
    });

    test('a reminder due date must be a real date', () async {
      expect(
        (await _commit([
          _newOp('$base/maintenance/m1', _maintenanceDoc(vehicleId: 'v1')),
        ], auth: alice)).ok,
        isTrue,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/reminders/nextService_m1',
            _reminderDoc(
              vehicleId: 'v1',
              sourceId: 'm1',
              dueDate: '2027-02-29',
            ),
          ),
        ], auth: alice)).status,
        403,
      );
      expect(
        (await _commit([
          _newOp(
            '$base/reminders/nextService_m1',
            _reminderDoc(
              vehicleId: 'v1',
              sourceId: 'm1',
              dueDate: '2028-02-29',
            ),
          ),
        ], auth: alice)).ok,
        isTrue,
      );
    });
  });

  group('fix 3: text length as the rules count it (UTF-16 code units)', () {
    final alice = _token('alice');
    const base = 'users/alice/vehicles/v1';

    setUp(() async {
      expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
    });

    // Must match ExpenseValidators / MaintenanceValidators in the app.
    test('expense note: 100 units accepted, 101 rejected', () async {
      var n = 0;
      Future<int> note(String text) async => (await _commit([
        _newOp(
          '$base/expenses/n${n++}',
          _expenseDoc(vehicleId: 'v1', note: text),
        ),
      ], auth: alice)).status;
      expect(await note('a' * 100), 200);
      expect(await note('a' * 101), 403);
      expect(await note('א' * 100), 200, reason: 'Hebrew');
      expect(await note('א' * 101), 403, reason: 'Hebrew');
      expect(await note('ع' * 100), 200, reason: 'Arabic');
      expect(await note('ع' * 101), 403, reason: 'Arabic');
      expect(await note('\u{1F600}' * 50), 200, reason: '50 emoji = 100 units');
      expect(await note('\u{1F600}' * 51), 403, reason: '51 emoji = 102 units');
      expect(await note('${'a' * 98}\u{1F600}'), 200, reason: 'mixed, 100');
      expect(await note('${'a' * 99}\u{1F600}'), 403, reason: 'mixed, 101');
      expect(
        await note('\u{1F44D}\u{1F3FD}' * 25),
        200,
        reason: '25 x 4 units',
      );
      expect(
        await note('\u{1F44D}\u{1F3FD}' * 26),
        403,
        reason: '26 x 4 units',
      );
    });

    test('maintenance description: 500 units accepted, 501 rejected', () async {
      var n = 0;
      Future<int> description(String text) async => (await _commit([
        _newOp('$base/maintenance/d${n++}', {
          ..._maintenanceDoc(vehicleId: 'v1'),
          'description': text,
        }),
      ], auth: alice)).status;
      expect(await description('א' * 500), 200);
      expect(await description('א' * 501), 403);
      expect(await description('\u{1F600}' * 250), 200);
      expect(await description('\u{1F600}' * 251), 403);
    });
  });

  group('fix 5: next-service reminders reference a periodic service', () {
    final alice = _token('alice');
    const base = 'users/alice/vehicles/v1';
    const base2 = 'users/alice/vehicles/v2';

    setUp(() async {
      expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
      expect((await _create('alice', 'v2', _vehicle())).ok, isTrue);
      final r = await _commit([
        _newOp('$base/maintenance/m1', _maintenanceDoc(vehicleId: 'v1')),
        _newOp(
          '$base/maintenance/r1',
          _maintenanceDoc(vehicleId: 'v1', type: 'repair'),
        ),
        _newOp('$base2/maintenance/m2', _maintenanceDoc(vehicleId: 'v2')),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
    });

    Future<int> reminder(
      String vehiclePath,
      String id,
      Map<String, Object?> data,
    ) async => (await _commit([
      _newOp('$vehiclePath/reminders/$id', data),
    ], auth: alice)).status;

    test('only for an existing periodic service of the same vehicle', () async {
      expect(
        await reminder(
          base,
          'nextService_m1',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm1'),
        ),
        200,
      );
      // Retry of the same suggestion updates it.
      expect(
        (await _commit([
          _updateOp('$base/reminders/nextService_m1', {
            'dueDate': '2027-06-01',
          }),
        ], auth: alice)).ok,
        isTrue,
      );
      expect(
        await reminder(
          base,
          'nextService_missing',
          _reminderDoc(vehicleId: 'v1', sourceId: 'missing'),
        ),
        403,
        reason: 'no such record',
      );
      expect(
        await reminder(
          base,
          'nextService_r1',
          _reminderDoc(vehicleId: 'v1', sourceId: 'r1'),
        ),
        403,
        reason: 'not a periodic service',
      );
      expect(
        await reminder(
          base,
          'nextService_m2',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm2'),
        ),
        403,
        reason: 'record of another vehicle',
      );
      expect(
        await reminder(
          base2,
          'nextService_m1',
          _reminderDoc(vehicleId: 'v2', sourceId: 'm1'),
        ),
        403,
        reason: 'record of another vehicle',
      );
      expect(
        await reminder(
          base,
          'nextService_m1x',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm1'),
        ),
        403,
        reason: 'id must match the record',
      );
      expect(
        await reminder(
          base,
          'other',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm1'),
        ),
        403,
      );
      expect(
        await reminder(
          base,
          'nextService_m1',
          _reminderDoc(vehicleId: 'v1', sourceId: '../../v2/maintenance/m2'),
        ),
        403,
      );
      expect(
        await reminder(
          base,
          'nextService_',
          _reminderDoc(vehicleId: 'v1', sourceId: ''),
        ),
        403,
      );
    });

    test('record and reminder can be created in one write', () async {
      final r = await _commit([
        _newOp('$base/maintenance/m3', _maintenanceDoc(vehicleId: 'v1')),
        _newOp(
          '$base/reminders/nextService_m3',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm3'),
        ),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
    });

    test('deleting the record must delete its reminder too', () async {
      expect(
        await reminder(
          base,
          'nextService_m1',
          _reminderDoc(vehicleId: 'v1', sourceId: 'm1'),
        ),
        200,
      );
      expect(
        (await _delete('$base/maintenance/m1', auth: alice)).status,
        403,
        reason: 'would orphan the reminder',
      );
      final r = await _commit([
        _deleteOp('$base/maintenance/m1'),
        _deleteOp('$base/reminders/nextService_m1'),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
      // A record without a reminder is deleted on its own.
      expect((await _delete('$base/maintenance/r1', auth: alice)).ok, isTrue);
    });

    test(
      'changing the type away from periodic service drops the reminder',
      () async {
        expect(
          await reminder(
            base,
            'nextService_m1',
            _reminderDoc(vehicleId: 'v1', sourceId: 'm1'),
          ),
          200,
        );
        expect(
          (await _commit([
            _updateOp('$base/maintenance/m1', {'type': 'repair'}),
          ], auth: alice)).status,
          403,
        );
        // Other edits keep the reminder.
        expect(
          (await _commit([
            _updateOp('$base/maintenance/m1', {'costAgorot': 1}),
          ], auth: alice)).ok,
          isTrue,
        );
        final r = await _commit([
          _updateOp('$base/maintenance/m1', {'type': 'repair'}),
          _deleteOp('$base/reminders/nextService_m1'),
        ], auth: alice);
        expect(r.ok, isTrue, reason: r.body);
      },
    );
  });

  group('Invoice Scanning (INV-FR-05/06/08/12, INV-AC-11)', () {
    const base = 'users/alice/vehicles/v1';
    const filePath = '$base/invoices/inv1/$_file.jpg';

    Map<String, Object?> invoice({
      String status = 'pending',
      String path = filePath,
      String type = 'jpg',
      int size = 120000,
      String? recordId,
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'status': status,
      'filePath': path,
      'fileType': type,
      'fileSize': size,
      'fileName': null,
      'maintenanceRecordId': recordId,
    };

    Map<String, Object?> record({String id = 'inv1'}) => {
      ..._maintenanceDoc(vehicleId: 'v1', type: 'repair'),
      'source': 'invoice',
      'invoiceId': id,
    };

    Future<_Response> createInvoice(
      Map<String, Object?> data, {
      String id = 'inv1',
      String? auth,
    }) => _write(
      '$base/invoices/$id',
      data,
      auth: auth ?? alice,
      serverTime: const ['createdAt', 'updatedAt'],
      create: true,
    );

    /// The app's approval: the record and the invoice in one commit.
    Future<_Response> approve({
      String invoiceId = 'inv1',
      String recordId = 'inv1',
      Map<String, Object?>? recordData,
    }) => _commit([
      _newOp('$base/maintenance/$recordId', recordData ?? record()),
      _updateOp('$base/invoices/$invoiceId', {
        'status': 'approved',
        'maintenanceRecordId': recordId,
      }),
    ], auth: alice);

    setUp(() async {
      await _create('alice', 'v1', _vehicle());
    });

    test('the owner records a pending invoice with its file', () async {
      final r = await createInvoice(invoice());
      expect(r.ok, isTrue, reason: r.body);
      expect((await _get('$base/invoices/inv1', auth: alice)).ok, isTrue);
    });

    test('INV-AC-11: another user cannot read or create invoices', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      expect((await _get('$base/invoices/inv1', auth: bob)).status, 403);
      expect(
        (await createInvoice(invoice(), id: 'inv2', auth: bob)).status,
        403,
      );
    });

    test('INV-FR-02/12: the file must be a JPG/PNG/PDF up to 10 MB in the '
        "invoice's own folder", () async {
      for (final bad in [
        invoice(path: '$base/invoices/other/$_file.jpg'),
        invoice(path: 'users/alice/vehicles/v2/invoices/inv1/$_file.jpg'),
        invoice(path: 'users/bob/vehicles/v1/invoices/inv1/$_file.jpg'),
        invoice(path: '$base/invoices/inv1/$_file.gif', type: 'gif'),
        invoice(path: '$base/invoices/inv1/$_file.png'), // type mismatch
        invoice(size: 10485761),
        invoice(size: 0),
        {...invoice(), 'extra': 1},
      ]) {
        expect((await createInvoice(bad)).status, 403, reason: '$bad');
      }
    });

    test(
      'an invoice is created pending only, never already approved',
      () async {
        expect(
          (await createInvoice(invoice(status: 'approved', recordId: 'inv1')))
              .status,
          403,
        );
        expect((await createInvoice(invoice(status: 'rejected'))).status, 403);
      },
    );

    test('INV-FR-06: confirming creates the record and approves the invoice '
        'in one write', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      final r = await approve();
      expect(r.ok, isTrue, reason: r.body);
    });

    test('INV-FR-05: an invoice cannot be approved without its record, and '
        'an invoice record cannot be created without the approval', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      final approvalOnly = await _commit([
        _updateOp('$base/invoices/inv1', {
          'status': 'approved',
          'maintenanceRecordId': 'inv1',
        }),
      ], auth: alice);
      expect(approvalOnly.status, 403);
      final recordOnly = await _commit([
        _newOp('$base/maintenance/inv1', record()),
      ], auth: alice);
      expect(recordOnly.status, 403);
    });

    test('the record has the id of its invoice and no attachment', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      expect(
        (await approve(
          recordId: 'other',
          recordData: record(id: 'inv1'),
        )).status,
        403,
      );
      expect(
        (await approve(
          recordData: {
            ...record(),
            'attachmentPath': '$base/maintenance/inv1/$_file.jpg',
            'attachmentType': 'jpg',
            'attachmentSize': 1000,
          },
        )).status,
        403,
      );
    });

    test('an invoice is linked to at most one record: a decided invoice '
        'never changes again', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      expect((await approve()).ok, isTrue);
      // Delete the record, then try to create another one from it.
      final del = await _delete('$base/maintenance/inv1', auth: alice);
      expect(del.ok, isTrue, reason: del.body);
      expect((await approve()).status, 403);
      expect(
        (await _commit([
          _updateOp('$base/invoices/inv1', {'status': 'rejected'}),
        ], auth: alice)).status,
        403,
      );
    });

    test('INV-FR-05: leaving the review rejects the invoice; the file never '
        'changes', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      expect(
        (await _commit([
          _updateOp('$base/invoices/inv1', {
            'filePath': '$base/invoices/inv1/BbCdEfGhIjKlMnOpQrSt.jpg',
          }),
        ], auth: alice)).status,
        403,
      );
      final r = await _commit([
        _updateOp('$base/invoices/inv1', {'status': 'rejected'}),
      ], auth: alice);
      expect(r.ok, isTrue, reason: r.body);
      expect(
        (await _commit([
          _updateOp('$base/invoices/inv1', {'status': 'pending'}),
        ], auth: alice)).status,
        403,
      );
    });

    test('archived vehicles get no invoices; deleting the vehicle removes '
        'them', () async {
      expect((await createInvoice(invoice())).ok, isTrue);
      await _setStatus('alice', 'v1', 'archived');
      expect(
        (await createInvoice(
          invoice(path: '$base/invoices/inv2/$_file.jpg'),
          id: 'inv2',
        )).status,
        403,
      );
      expect((await _delete('$base/invoices/inv1', auth: alice)).status, 403);
      await _setStatus('alice', 'v1', 'deleted');
      expect((await _delete('$base/invoices/inv1', auth: alice)).ok, isTrue);
    });

    test('INV-FR-08: the consent is stored in the account with the server '
        'date, and only the owner can read or change it', () async {
      Future<_Response> consent(
        Map<String, Object?> data, {
        String? auth,
        List<String> serverTime = const ['invoiceAiConsentAt'],
      }) => _write(
        'users/alice',
        data,
        auth: auth ?? alice,
        serverTime: serverTime,
        merge: true,
      );

      expect((await consent({'invoiceAiConsent': true})).ok, isTrue);
      expect((await _get('users/alice', auth: alice)).ok, isTrue);
      expect((await _get('users/alice', auth: bob)).status, 403);
      expect((await consent({'invoiceAiConsent': false})).ok, isTrue);
      expect(
        (await consent({'invoiceAiConsent': true}, auth: bob)).status,
        403,
      );
      expect((await consent({'invoiceAiConsent': 'yes'})).status, 403);
      expect(
        (await consent({
          'invoiceAiConsent': true,
          'invoiceAiConsentAt': DateTime(2020),
        }, serverTime: const [])).status,
        403,
      );
      expect(
        (await consent({'invoiceAiConsent': true, 'name': 'Alice'})).status,
        403,
      );
    });

    test('FR-005 account deletion: only the owner can delete the account '
        'document, also when it holds the consent', () async {
      final stored = await _write(
        'users/alice',
        {'invoiceAiConsent': true},
        auth: alice,
        serverTime: const ['invoiceAiConsentAt'],
        merge: true,
      );
      expect(stored.ok, isTrue, reason: stored.body);

      // Another user and a signed-out request are refused.
      expect((await _delete('users/alice', auth: bob)).status, 403);
      expect(
        (await _request(
          'POST',
          '$_db:commit',
          body: {
            'writes': [_deleteOp('users/alice')],
          },
        )).status,
        403,
      );
      expect((await _get('users/alice', auth: alice)).ok, isTrue);

      // The owner can delete it (FirestoreUserRecordStore.delete).
      final deleted = await _delete('users/alice', auth: alice);
      expect(deleted.ok, isTrue, reason: deleted.body);
      expect((await _get('users/alice', auth: alice)).status, 404);

      // Deleting a document that is already gone succeeds (safe retry).
      expect((await _delete('users/alice', auth: alice)).ok, isTrue);
    });
  });

  group('Service Reminders (F6, REM §9.1)', () {
    const base = 'users/alice/vehicles/v1';
    const insurance = '$base/reminders/insurance';
    const license = '$base/reminders/license';

    Map<String, Object?> dateReminder(
      String type,
      String dueDate, {
      String status = 'active',
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'type': type,
      'dueDate': dueDate,
      'status': status,
      'sourceType': 'vehicle',
      'sourceId': type == 'insurance' ? 'insuranceExpiry' : 'licenseExpiry',
    };

    Map<String, Object?> vehicleWithDates({
      String? insuranceExpiry = '2027-03-31',
      String? licenseExpiry = '2027-06-30',
    }) => {
      ..._vehicle(),
      'insuranceExpiry': insuranceExpiry,
      'licenseExpiry': licenseExpiry,
    };

    Map<String, Object?> newVehicleOp(Map<String, Object?> data) => _setOp(
      _vehiclePath('alice', 'v1'),
      data,
      serverTime: const ['createdAt', 'updatedAt'],
      create: true,
    );

    Map<String, Object?> vehicleUpdateOp(Map<String, Object?> changes) =>
        _updateOp(_vehiclePath('alice', 'v1'), changes);

    Future<_Response> commit(List<Map<String, Object?>> writes, {String? as}) =>
        _commit(writes, auth: as ?? _token('alice'));

    /// The vehicle with both dates and both reminders, as the app saves it.
    Future<void> seedVehicleWithReminders() async {
      final r = await commit([
        newVehicleOp(vehicleWithDates()),
        _newOp(insurance, dateReminder('insurance', '2027-03-31')),
        _newOp(license, dateReminder('license', '2027-06-30')),
      ]);
      expect(r.ok, isTrue, reason: r.body);
    }

    Future<int> setStatus(String path, String status) async => (await commit([
      _updateOp(path, {'status': status}),
    ])).status;

    test('REM-FR-01: created together with a new vehicle, following its '
        'dates', () async {
      await seedVehicleWithReminders();
      expect((await _get(insurance, auth: _token('alice'))).ok, isTrue);
    });

    test('REM-FR-01: the due date must be the vehicle date', () async {
      expect(
        (await commit([
          newVehicleOp(vehicleWithDates()),
          _newOp(insurance, dateReminder('insurance', '2027-04-01')),
        ])).status,
        403,
        reason: 'not the vehicle date',
      );
      expect(
        (await commit([
          newVehicleOp(vehicleWithDates(insuranceExpiry: null)),
          _newOp(insurance, dateReminder('insurance', '2027-03-31')),
        ])).status,
        403,
        reason: 'the vehicle has no insurance date',
      );
      expect(
        (await commit([
          newVehicleOp(vehicleWithDates()),
          _newOp(insurance, dateReminder('license', '2027-06-30')),
        ])).status,
        403,
        reason: 'type must match the id',
      );
      expect(
        (await commit([
          newVehicleOp(vehicleWithDates()),
          _newOp(insurance, {
            ...dateReminder('insurance', '2027-03-31'),
            'sourceId': 'licenseExpiry',
          }),
        ])).status,
        403,
      );
    });

    test(
      'REM-FR-01: a new reminder is active and has only its fields',
      () async {
        for (final data in [
          dateReminder('insurance', '2027-03-31', status: 'completed'),
          dateReminder('insurance', '2027-03-31', status: 'overdue'),
          {
            ...dateReminder('insurance', '2027-03-31'),
            'completedRecordId': 'm1',
          },
          {...dateReminder('insurance', '2027-03-31'), 'note': 'x'},
        ]) {
          expect(
            (await commit([
              newVehicleOp(vehicleWithDates()),
              _newOp(insurance, data),
            ])).status,
            403,
            reason: '$data',
          );
        }
      },
    );

    test(
      'REM-FR-04: a date change moves the reminder in the same write',
      () async {
        await seedVehicleWithReminders();
        expect(
          (await commit([
            _updateOp(insurance, {'dueDate': '2027-04-30'}),
          ])).status,
          403,
          reason: 'the vehicle date did not change',
        );
        final r = await commit([
          vehicleUpdateOp({'insuranceExpiry': '2027-04-30'}),
          _updateOp(insurance, {'dueDate': '2027-04-30'}),
        ]);
        expect(r.ok, isTrue, reason: r.body);
      },
    );

    test(
      'REM-FR-01/04: removing the date removes the reminder (only then)',
      () async {
        await seedVehicleWithReminders();
        expect((await _delete(insurance, auth: _token('alice'))).status, 403);
        final r = await commit([
          vehicleUpdateOp({'insuranceExpiry': null}),
          _deleteOp(insurance),
        ]);
        expect(r.ok, isTrue, reason: r.body);
      },
    );

    test('REM-FR-01/05, D4: allowed state changes', () async {
      await seedVehicleWithReminders();
      expect(await setStatus(insurance, 'cancelled'), 200);
      expect(
        await setStatus(insurance, 'completed'),
        403,
        reason: 'turn it on first',
      );
      expect(await setStatus(insurance, 'active'), 200);
      expect(await setStatus(insurance, 'completed'), 200);
      expect(
        await setStatus(insurance, 'active'),
        403,
        reason: 'done stays done for the same date',
      );
      expect(await setStatus(insurance, 'cancelled'), 403);
      // A new date starts a new period.
      final r = await commit([
        vehicleUpdateOp({'insuranceExpiry': '2028-03-31'}),
        _updateOp(insurance, {'dueDate': '2028-03-31', 'status': 'active'}),
      ]);
      expect(r.ok, isTrue, reason: r.body);
      expect(
        (await commit([
          _updateOp(license, {'status': 'cancelled', 'dueDate': '2027-06-30'}),
        ])).status,
        200,
        reason: 'same date, only the status changes',
      );
    });

    test('REM-FR-10: an archived vehicle\'s reminders do not change', () async {
      await seedVehicleWithReminders();
      await _setStatus('alice', 'v1', 'archived');
      expect(await setStatus(insurance, 'cancelled'), 403);
      expect(await setStatus(insurance, 'completed'), 403);
      expect((await _delete(insurance, auth: _token('alice'))).status, 403);
    });

    test('permanent deletion removes the vehicle-date reminders', () async {
      await seedVehicleWithReminders();
      await _setStatus('alice', 'v1', 'deleted');
      final r = await commit([_deleteOp(insurance), _deleteOp(license)]);
      expect(r.ok, isTrue, reason: r.body);
    });

    test('REM-FR-11: only the owner reads or changes reminders', () async {
      await seedVehicleWithReminders();
      final bob = _token('bob');
      expect((await _get(insurance, auth: bob)).status, 403);
      expect(
        (await commit([
          _updateOp(insurance, {'status': 'cancelled'}),
        ], as: bob)).status,
        403,
      );
    });

    group('next service (REM-FR-02/05)', () {
      const reminder = '$base/reminders/nextService_m1';

      setUp(() async {
        // The vehicle exists before its records, as in the app.
        final v = await commit([newVehicleOp(_vehicle())]);
        expect(v.ok, isTrue, reason: v.body);
        final r = await commit([
          _newOp('$base/maintenance/m1', _maintenanceDoc(vehicleId: 'v1')),
          _newOp(reminder, _reminderDoc(vehicleId: 'v1', sourceId: 'm1')),
        ]);
        expect(r.ok, isTrue, reason: r.body);
      });

      Map<String, Object?> completion(String recordId) => _updateOp(reminder, {
        'status': 'completed',
        'completedRecordId': recordId,
      });

      test(
        'REM-AC-03: done together with its new maintenance record',
        () async {
          final r = await commit([
            _newOp('$base/maintenance/m2', _maintenanceDoc(vehicleId: 'v1')),
            completion('m2'),
          ]);
          expect(r.ok, isTrue, reason: r.body);
          // Done stays done.
          expect(await setStatus(reminder, 'active'), 403);
          expect(await setStatus(reminder, 'cancelled'), 403);
          expect(
            (await commit([
              _updateOp(reminder, {'completedRecordId': 'm1'}),
            ])).status,
            403,
          );
        },
      );

      test('the linked record must exist, belong to the vehicle and not be '
          'the source service', () async {
        expect(
          (await commit([completion('missing')])).status,
          403,
          reason: 'no such record',
        );
        expect(
          (await commit([completion('m1')])).status,
          403,
          reason: 'the service the reminder came from',
        );
        expect(
          (await commit([
            _newOp('$base/maintenance/m2', _maintenanceDoc(vehicleId: 'v1')),
            _updateOp(reminder, {
              'status': 'completed',
              'completedRecordId': '../../v2/maintenance/m2',
            }),
          ])).status,
          403,
          reason: 'one document id only',
        );
        expect(
          (await commit([
            _newOp('$base/maintenance/m2', _maintenanceDoc(vehicleId: 'v1')),
            _updateOp(reminder, {
              'status': 'completed',
              'completedRecordId': 'm2',
              'dueDate': '2027-09-01',
            }),
          ])).status,
          403,
          reason: 'nothing else changes when completing',
        );
      });

      test('turned off and on; never created as done', () async {
        expect(await setStatus(reminder, 'cancelled'), 200);
        expect(
          (await commit([
            _newOp('$base/maintenance/m2', _maintenanceDoc(vehicleId: 'v1')),
            completion('m2'),
          ])).status,
          403,
          reason: 'a turned-off reminder is turned on first',
        );
        expect(await setStatus(reminder, 'active'), 200);
        expect(
          (await commit([
            _newOp('$base/maintenance/m3', _maintenanceDoc(vehicleId: 'v1')),
            _newOp('$base/reminders/nextService_m3', {
              ..._reminderDoc(vehicleId: 'v1', sourceId: 'm3'),
              'status': 'completed',
            }),
          ])).status,
          403,
        );
      });
    });
  });

  _findMyCarRules(alice: alice, bob: bob);

  test('anything outside the defined paths is denied', () async {
    expect((await _write('users/alice', {'x': 1}, auth: alice)).status, 403);
    expect((await _get('users/alice', auth: bob)).status, 403);
    expect((await _write('public/x', {'x': 1}, auth: alice)).status, 403);
  });
}

// ------------------------------------------------------------ Find My Car

/// Find My Car (FMC PRD §9.1): users/{uid}/parking/current, as
/// FirestoreParkingRepository writes it. Traceability: FMC-FR-02/04/05/06/
/// 08/12/13/14/15, FMC-AC-06/08/10/14, decision D3.
void _findMyCarRules({required String alice, required String bob}) {
  group('Find My Car (FMC §9.1)', () {
    const spot = 'users/alice/parking/current';

    DateTime inMinutes(int minutes) =>
        DateTime.now().add(Duration(minutes: minutes));

    Map<String, Object?> parking({
      String ownerId = 'alice',
      Object? latitude = 32.0853,
      Object? longitude = 34.7818,
      Object? accuracy = 12.5,
      Object? note,
      Object? endTime,
      Object? reminder,
    }) => {
      'ownerId': ownerId,
      'latitude': latitude,
      'longitude': longitude,
      'accuracyMeters': accuracy,
      'note': note,
      'endTime': endTime,
      'reminderMinutes': reminder,
    };

    Map<String, Object?> noteOnly(Object? note, {Object? endTime}) => parking(
      latitude: null,
      longitude: null,
      accuracy: null,
      note: note,
      endTime: endTime,
    );

    /// A new or replacing spot (`tx.set`, savedAt = server time).
    Future<_Response> save(
      Map<String, Object?> data, {
      String? auth,
      String path = spot,
    }) =>
        _write(path, data, auth: auth ?? alice, serverTime: const ['savedAt']);

    /// An edit (`tx.update` of the given fields only).
    Future<_Response> edit(Map<String, Object?> changes, {String? auth}) =>
        _write(spot, changes, auth: auth ?? alice, merge: true);

    /// A stored spot written past the rules (test setup), e.g. one whose
    /// end time has passed.
    Future<void> seed(Map<String, Object?> data) async {
      final r = await _write(spot, {
        ...data,
        'savedAt': DateTime.now().subtract(const Duration(hours: 3)),
      }, auth: _admin);
      expect(r.ok, isTrue, reason: r.body);
    }

    Future<Map<String, dynamic>> fields() async {
      final r = await _get(spot, auth: alice);
      expect(r.ok, isTrue, reason: r.body);
      return (jsonDecode(r.body) as Map<String, dynamic>)['fields']
          as Map<String, dynamic>;
    }

    group('owner only (FMC-FR-14)', () {
      test('the owner saves and reads the spot', () async {
        final r = await save(parking(note: 'B14'));
        expect(r.ok, isTrue, reason: r.body);
        expect((await _get(spot, auth: alice)).ok, isTrue);
      });

      test('reading a missing spot is allowed for the owner', () async {
        expect((await _get(spot, auth: alice)).status, 404);
      });

      test('another user cannot read, save, change or delete it', () async {
        expect((await save(parking())).ok, isTrue);
        expect((await _get(spot, auth: bob)).status, 403);
        expect((await _get('users/alice/parking', auth: bob)).status, 403);
        expect((await save(parking(), auth: bob)).status, 403);
        expect((await edit({'note': 'x'}, auth: bob)).status, 403);
        expect((await _delete(spot, auth: bob)).status, 403);
        expect((await _get(spot, auth: alice)).ok, isTrue, reason: 'kept');
      });

      test('a signed-out visitor cannot read or write', () async {
        expect((await save(parking())).ok, isTrue);
        expect((await _get(spot)).status, 403);
        final r = await _request(
          'POST',
          '$_db:commit',
          body: {
            'writes': [
              _setOp(spot, parking(), serverTime: const ['savedAt']),
            ],
          },
        );
        expect(r.status, 403);
      });

      test('nobody saves a spot for someone else', () async {
        expect(
          (await save(parking(ownerId: 'bob'), auth: bob)).status,
          403,
          reason: 'own token, another user\'s path',
        );
        expect(
          (await save(
            parking(ownerId: 'alice'),
            auth: bob,
            path: 'users/bob/parking/current',
          )).status,
          403,
          reason: 'own path, claiming another owner',
        );
        expect(
          (await save(
            parking(ownerId: 'bob'),
            auth: bob,
            path: 'users/bob/parking/current',
          )).ok,
          isTrue,
        );
      });
    });

    group('one spot per account', () {
      test('no other document id', () async {
        for (final id in ['other', 'current2', 'v1']) {
          expect(
            (await save(parking(), path: 'users/alice/parking/$id')).status,
            403,
            reason: id,
          );
          expect(
            (await _get('users/alice/parking/$id', auth: alice)).status,
            403,
          );
        }
      });

      test('a new spot replaces the current one (FMC-FR-13)', () async {
        expect((await save(parking(note: 'first'))).ok, isTrue);
        final r = await save(noteOnly('second', endTime: inMinutes(60)));
        expect(r.ok, isTrue, reason: r.body);
        final f = await fields();
        expect(f['note'], {'stringValue': 'second'});
        expect(f['latitude'], {'nullValue': null});
      });

      test('a rejected replacement keeps the current spot', () async {
        expect((await save(parking(note: 'kept'))).ok, isTrue);
        expect((await save(noteOnly(''))).status, 403);
        expect((await fields())['note'], {'stringValue': 'kept'});
      });

      test('independent of vehicles: no vehicle is needed', () async {
        expect((await _get('users/alice/vehicles', auth: alice)).ok, isTrue);
        expect((await save(parking())).ok, isTrue);
      });
    });

    group('structure and values', () {
      test('the time saved is the server\'s', () async {
        expect(
          (await _write(spot, {
            ...parking(),
            'savedAt': DateTime.now(),
          }, auth: alice)).status,
          403,
        );
      });

      test('missing or unknown fields are rejected', () async {
        expect((await save(parking()..remove('note'))).status, 403);
        expect((await save(parking()..remove('ownerId'))).status, 403);
        expect((await save({...parking(), 'vehicleId': 'v1'})).status, 403);
      });

      test('invalid values are rejected', () async {
        final invalid = <String, Map<String, Object?>>{
          'latitude only': parking(longitude: null, accuracy: null),
          'longitude only': parking(latitude: null, accuracy: null),
          'latitude 90.5': parking(latitude: 90.5),
          'latitude -90.5': parking(latitude: -90.5),
          'longitude 180.5': parking(longitude: 180.5),
          'longitude -181': parking(longitude: -181),
          'latitude as text': parking(latitude: '32'),
          'accuracy 0': parking(accuracy: 0),
          'accuracy negative': parking(accuracy: -1.5),
          'accuracy above 100 km': parking(accuracy: 100000.5),
          'accuracy as text': parking(accuracy: '10'),
          'accuracy without location': parking(
            latitude: null,
            longitude: null,
            note: 'B14',
          ),
          'note as number': parking(note: 7),
          'end time as text': parking(endTime: '18:00'),
          'reminder without end time': parking(reminder: 15),
          'reminder 20': parking(endTime: inMinutes(120), reminder: 20),
          'reminder 0': parking(endTime: inMinutes(120), reminder: 0),
          'reminder 15.0': parking(endTime: inMinutes(120), reminder: 15.0),
        };
        for (final MapEntry(:key, :value) in invalid.entries) {
          expect((await save(value)).status, 403, reason: key);
        }
      });

      test('valid boundaries are accepted', () async {
        final valid = <String, Map<String, Object?>>{
          'corner 90/180': parking(latitude: 90, longitude: 180),
          'corner -90/-180': parking(latitude: -90.0, longitude: -180.0),
          'no accuracy': parking(accuracy: null),
          'accuracy 100 km': parking(accuracy: 100000),
          'accuracy as int': parking(accuracy: 30),
          'every reminder': parking(endTime: inMinutes(60), reminder: 30),
        };
        for (final MapEntry(:key, :value) in valid.entries) {
          final r = await save(value);
          expect(r.ok, isTrue, reason: '$key: ${r.body}');
        }
        for (final minutes in [5, 10, 15, 30]) {
          expect(
            (await save(parking(endTime: inMinutes(60), reminder: minutes))).ok,
            isTrue,
            reason: '$minutes',
          );
        }
      });

      test('a note-only spot needs a note (FMC-FR-04, FMC-AC-06)', () async {
        expect((await save(noteOnly(null))).status, 403);
        expect((await save(noteOnly(''))).status, 403);
        expect((await save(noteOnly('   '))).status, 403);
        expect((await save(noteOnly('Level -2, B14'))).ok, isTrue);
      });

      // Must match ParkingValidators.note (TextLimit, UTF-16 code units).
      test('note: 100 units accepted, 101 rejected (FMC-AC-08)', () async {
        for (final withLocation in [true, false]) {
          Future<int> note(String text) async =>
              (await save(withLocation ? parking(note: text) : noteOnly(text)))
                  .status;
          final where = withLocation ? 'with location' : 'note only';
          expect(await note('a' * 100), 200, reason: where);
          expect(await note('a' * 101), 403, reason: where);
          expect(await note('ק' * 100), 200, reason: 'Hebrew, $where');
          expect(await note('ק' * 101), 403, reason: 'Hebrew, $where');
          expect(await note('\u{1F697}' * 50), 200, reason: 'emoji, $where');
          expect(await note('\u{1F697}' * 51), 403, reason: 'emoji, $where');
          expect(await note('${'a' * 98}\u{1F697}'), 200, reason: where);
          expect(await note('${'a' * 99}\u{1F697}'), 403, reason: where);
          expect(
            await note('\u{1F44D}\u{1F3FD}' * 25),
            200,
            reason: 'skin tone, $where',
          );
          expect(
            await note('\u{1F44D}\u{1F3FD}' * 26),
            403,
            reason: 'skin tone, $where',
          );
        }
      });
    });

    group('end time and reminder (FMC-FR-06)', () {
      test('a new spot needs a future end time (FMC-AC-10)', () async {
        expect((await save(parking(endTime: inMinutes(-10)))).status, 403);
        expect((await save(parking(endTime: inMinutes(2)))).ok, isTrue);
      });

      test('a new spot\'s reminder must still be ahead', () async {
        expect(
          (await save(parking(endTime: inMinutes(10), reminder: 15))).status,
          403,
        );
        expect(
          (await save(parking(endTime: inMinutes(10), reminder: 5))).ok,
          isTrue,
        );
      });
    });

    group('editing', () {
      test('the note, end time and reminder can change', () async {
        expect((await save(parking(note: 'a'))).ok, isTrue);
        final before = (await fields())['savedAt'];
        final r = await edit({
          'note': 'b',
          'endTime': inMinutes(60),
          'reminderMinutes': 15,
        });
        expect(r.ok, isTrue, reason: r.body);
        expect((await edit({'note': null})).ok, isTrue, reason: 'cleared');
        expect(
          (await edit({'endTime': null, 'reminderMinutes': null})).ok,
          isTrue,
        );
        expect((await fields())['savedAt'], before, reason: 'kept');
      });

      test('the time saved and the location never change', () async {
        expect((await save(parking())).ok, isTrue);
        expect((await edit({'savedAt': DateTime.now()})).status, 403);
        expect((await edit({'latitude': 31.0})).status, 403);
        expect((await edit({'accuracyMeters': 5.0})).status, 403);
        expect((await edit({'ownerId': 'bob'})).status, 403);
        expect(
          (await edit({'latitude': null, 'longitude': null})).status,
          403,
          reason: 'turning it into a note-only spot',
        );
      });

      test('a note-only spot keeps a note (FMC-FR-05)', () async {
        expect((await save(noteOnly('B14'))).ok, isTrue);
        expect((await edit({'note': null})).status, 403);
        expect((await edit({'note': ' '})).status, 403);
        expect((await edit({'note': 'C3'})).ok, isTrue);
        expect((await edit({'note': 'ק' * 101})).status, 403);
      });

      test('a newly selected end time or reminder is checked', () async {
        expect((await save(parking(endTime: inMinutes(60)))).ok, isTrue);
        expect((await edit({'endTime': inMinutes(-5)})).status, 403);
        expect((await edit({'reminderMinutes': 15})).ok, isTrue);
        // A changed end time re-checks the kept reminder.
        expect((await edit({'endTime': inMinutes(20)})).ok, isTrue);
        expect((await edit({'endTime': inMinutes(10)})).status, 403);
        // A changed reminder is checked against the kept end time.
        expect((await edit({'reminderMinutes': 30})).status, 403);
        expect((await edit({'reminderMinutes': 5})).ok, isTrue);
      });
    });

    group('a spot whose time ended (FMC-FR-08, FMC-AC-14, D3)', () {
      setUp(
        () => seed(parking(note: 'a', endTime: inMinutes(-60), reminder: 30)),
      );

      test('stays readable', () async {
        expect((await fields())['note'], {'stringValue': 'a'});
      });

      test('the note can still change', () async {
        final r = await edit({'note': 'b'});
        expect(r.ok, isTrue, reason: r.body);
      });

      test('the end time can be removed or moved ahead', () async {
        expect(
          (await edit({'endTime': inMinutes(90), 'reminderMinutes': 30})).ok,
          isTrue,
        );
        await seed(parking(endTime: inMinutes(-60), reminder: 30));
        expect(
          (await edit({'endTime': null, 'reminderMinutes': null})).ok,
          isTrue,
        );
      });

      test('a reminder cannot be newly selected', () async {
        expect((await edit({'reminderMinutes': 5})).status, 403);
      });

      test('a past end time cannot be newly selected', () async {
        expect((await edit({'endTime': inMinutes(-30)})).status, 403);
      });
    });

    group('removing (FMC-FR-12, FMC-FR-15)', () {
      test('the owner removes the spot; nothing is kept', () async {
        expect((await save(parking())).ok, isTrue);
        expect((await _delete(spot, auth: alice)).ok, isTrue);
        expect((await _get(spot, auth: alice)).status, 404);
      });

      test('removing a spot that is already gone succeeds', () async {
        expect((await _delete(spot, auth: alice)).ok, isTrue);
      });

      test('no other document can be removed', () async {
        expect(
          (await _delete('users/alice/parking/other', auth: alice)).status,
          403,
        );
      });

      test('only the owner removes it (account deletion runs as the owner, '
          'before the account)', () async {
        expect((await save(parking())).ok, isTrue);
        expect((await _delete(spot, auth: bob)).status, 403);
        expect((await _get(spot, auth: alice)).ok, isTrue);
        expect((await _delete(spot, auth: alice)).ok, isTrue);
      });
    });

    group('independent of vehicles (FMC §6.4)', () {
      test('archiving and deleting a vehicle leave the spot', () async {
        expect((await _create('alice', 'v1', _vehicle())).ok, isTrue);
        expect((await save(parking())).ok, isTrue);
        expect(
          (await _update('alice', 'v1', {'status': 'archived'})).ok,
          isTrue,
        );
        expect((await _get(spot, auth: alice)).ok, isTrue);
        expect((await _update('alice', 'v1', {'status': 'deleted'})).ok, isTrue);
        expect(
          (await _delete(_vehiclePath('alice', 'v1'), auth: alice)).ok,
          isTrue,
        );
        expect((await _get(spot, auth: alice)).ok, isTrue);
        expect((await edit({'note': 'Still here'})).ok, isTrue);
      });
    });
  });
}

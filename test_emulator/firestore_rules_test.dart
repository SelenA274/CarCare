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
// GAR-FR-06 / AC-05 (server-side validation), GAR-FR-08 (archive is
// read-only, no restore), GAR-FR-09 (delete only after marking);
// Maintenance Log MNT-FR-01/07/08, Fuel Log FUEL-FR-01/02, Expenses
// EXP-FR-01/02 (owner only, active vehicle, validated fields), FR-036
// (next-service reminder).
import 'dart:convert';
import 'dart:io';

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

/// Commits one write the way the SDK does: [data] fields, plus server
/// timestamps for [serverTime] fields.
Future<_Response> _write(
  String path,
  Map<String, Object?> data, {
  required String auth,
  List<String> serverTime = const [],
  bool create = false,
  bool merge = false,
}) => _request(
  'POST',
  '$_db:commit',
  auth: auth,
  body: {
    'writes': [
      {
        'update': {'name': '$_db/$path', 'fields': _fields(data)},
        if (merge) 'updateMask': {'fieldPaths': data.keys.toList()},
        if (serverTime.isNotEmpty)
          'updateTransforms': [
            for (final f in serverTime)
              {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'},
          ],
        if (create) 'currentDocument': {'exists': false},
      },
    ],
  },
);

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

Map<String, Object?> _vehicle({String ownerId = 'alice'}) => {
  'ownerId': ownerId,
  'make': 'Toyota',
  'model': 'Corolla',
  'year': 2020,
  'licensePlate': null,
  'odometerKm': null,
  'fuelType': null,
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
    test('only make, model and year are required', () async {
      final minimal = {
        'ownerId': 'alice',
        'make': 'Kia',
        'model': 'Niro',
        'year': 2022,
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
      'unknown fuel type': {..._vehicle(), 'fuelType': 'lpg'},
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
    }) => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      'date': '2026-11-02',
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
      // Deleting stays possible (permanent deletion of the vehicle).
      expect((await _delete('$base/fuel/f1', auth: alice)).ok, isTrue);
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

  test('anything outside users/{uid}/vehicles is denied', () async {
    expect((await _write('users/alice', {'x': 1}, auth: alice)).status, 403);
    expect((await _get('users/alice', auth: alice)).status, 403);
    expect((await _write('public/x', {'x': 1}, auth: alice)).status, 403);
  });
}

// Contract test: the real SupabaseFileStore (Flutter client) against the
// real carcare-files handler, over HTTP, on this machine only.
//
// The server uses in-memory storage and test signing keys; no Supabase or
// Firebase project is involved. Start it, then pass its JSON line:
//
//   node supabase/functions/carcare-files/tests/local_server.ts > server.json
//   CARCARE_CONTRACT=$(head -1 server.json) flutter test test_contract
//
// Skipped when CARCARE_CONTRACT is not set.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/files/supabase_file_store.dart';
import 'package:flutter_test/flutter_test.dart';

final Uint8List _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, //
]);
final Uint8List _jpg = Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0, 1]);

void main() {
  final raw = Platform.environment['CARCARE_CONTRACT'];
  final skip = raw == null ? 'CARCARE_CONTRACT not set' : null;
  final env = raw == null
      ? const <String, dynamic>{}
      : jsonDecode(raw) as Map<String, dynamic>;

  // The local server mounts the actions at /functions/v1/carcare-files/…
  // as well, because only the last path segment selects the action.
  SupabaseFileStore store(String? token) => SupabaseFileStore(
    config: SupabaseStorageConfig(url: env['url'] as String),
    accessToken: () async => token,
  );

  Matcher failsWith(DataFailure failure) => throwsA(
    isA<DataException>().having((e) => e.failure, 'failure', failure),
  );

  String path(String uid, String name) =>
      'users/$uid/vehicles/veh1/image/$name';

  group('file service contract (local)', skip: skip, () {
    late SupabaseFileStore a;
    late SupabaseFileStore b;
    late String uidA;
    late String uidB;

    setUpAll(() {
      a = store(env['tokenA'] as String);
      b = store(env['tokenB'] as String);
      uidA = env['uidA'] as String;
      uidB = env['uidB'] as String;
    });

    test('upload, download and delete with a valid token', () async {
      final p = path(uidA, 'one.png');
      await a.upload(
        p,
        PickedAttachment(bytes: _png, type: AttachmentType.png),
      );
      expect(await a.download(p), _png);
      await a.delete(p);
      await expectLater(a.download(p), failsWith(DataFailure.notFound));
    });

    test('expired and invalid tokens are permissionDenied', () async {
      final p = path(uidA, 'two.png');
      final attachment = PickedAttachment(
        bytes: _png,
        type: AttachmentType.png,
      );
      await expectLater(
        store(env['expiredToken'] as String).upload(p, attachment),
        failsWith(DataFailure.permissionDenied),
      );
      await expectLater(
        store('not-a-token').upload(p, attachment),
        failsWith(DataFailure.permissionDenied),
      );
    });

    test("user A cannot read, write or delete user B's files", () async {
      final p = path(uidB, 'b.png');
      await b.upload(
        p,
        PickedAttachment(bytes: _png, type: AttachmentType.png),
      );
      await expectLater(a.download(p), failsWith(DataFailure.permissionDenied));
      await expectLater(
        a.upload(
          path(uidB, 'x.png'),
          PickedAttachment(bytes: _png, type: AttachmentType.png),
        ),
        failsWith(DataFailure.permissionDenied),
      );
      await expectLater(a.delete(p), failsWith(DataFailure.permissionDenied));
      await expectLater(
        a.deleteFolder('users/$uidB/vehicles/veh1'),
        failsWith(DataFailure.permissionDenied),
      );
      expect(await b.download(p), _png);
      await b.deleteFolder('users/$uidB/vehicles/veh1');
    });

    test('content that does not match the type is rejected', () async {
      await expectLater(
        a.upload(
          path(uidA, 'fake.png'),
          PickedAttachment(bytes: _jpg, type: AttachmentType.png),
        ),
        failsWith(DataFailure.unsupportedFileType),
      );
    });

    test('oversized files are rejected by the client', () async {
      final big = Uint8List(AttachmentRules.maxBytes + 1)..setAll(0, _png);
      await expectLater(
        a.upload(
          path(uidA, 'big.png'),
          PickedAttachment(bytes: big, type: AttachmentType.png),
        ),
        failsWith(DataFailure.fileTooLarge),
      );
    });

    test('a 10 MB file is accepted', () async {
      final max = Uint8List(AttachmentRules.maxBytes)..setAll(0, _png);
      final p = path(uidA, 'max.png');
      await a.upload(p, PickedAttachment(bytes: max, type: AttachmentType.png));
      expect((await a.download(p)).length, AttachmentRules.maxBytes);
    });

    test('the 100 MB quota is enforced and freed by deletion', () async {
      final c = store(env['tokenC'] as String);
      final uidC = env['uidC'] as String;
      final quotaBytes = env['quotaBytes'] as int;
      expect(quotaBytes, 100 * 1024 * 1024);
      final tenMb = Uint8List(AttachmentRules.maxBytes)..setAll(0, _png);
      for (var i = 0; i < 10; i++) {
        await c.upload(
          path(uidC, 'q$i.png'),
          PickedAttachment(bytes: tenMb, type: AttachmentType.png),
        );
      }
      await expectLater(
        c.upload(
          path(uidC, 'over.png'),
          PickedAttachment(bytes: _png, type: AttachmentType.png),
        ),
        failsWith(DataFailure.storageQuotaExceeded),
      );
      // Another user is not affected.
      await a.upload(
        path(uidA, 'other.png'),
        PickedAttachment(bytes: _png, type: AttachmentType.png),
      );
      await c.deleteFolder('users/$uidC/vehicles/veh1');
      await c.upload(
        path(uidC, 'after.png'),
        PickedAttachment(bytes: _png, type: AttachmentType.png),
      );
    });

    test('deleteFolder removes every file and can be repeated', () async {
      for (final name in ['f1.png', 'f2.png']) {
        await a.upload(
          path(uidA, name),
          PickedAttachment(bytes: _png, type: AttachmentType.png),
        );
      }
      await a.deleteFolder('users/$uidA/vehicles/veh1');
      await a.deleteFolder('users/$uidA/vehicles/veh1');
      await expectLater(
        a.download(path(uidA, 'f1.png')),
        failsWith(DataFailure.notFound),
      );
    });
  });
}

// Shared file rules, error mapping and the Supabase Storage client, tested
// with a mock HTTP client (no network, no real Supabase project).
// Traceability: NFR-16 (JPG/PNG/PDF, 10 MB), GAR-FR-07, GAR-FR-10.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/data/firestore_error_mapper.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/files/supabase_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/fake_files.dart';

void main() {
  group('AttachmentRules', () {
    test('detects JPG, PNG and PDF by content, not by name', () {
      expect(
        AttachmentRules.detectType(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        ),
        AttachmentType.jpeg,
      );
      expect(AttachmentRules.detectType(testPngBytes), AttachmentType.png);
      expect(
        AttachmentRules.detectType(Uint8List.fromList(utf8.encode('%PDF-1.7'))),
        AttachmentType.pdf,
      );
      expect(
        AttachmentRules.detectType(Uint8List.fromList(utf8.encode('GIF89a'))),
        isNull,
      );
      expect(AttachmentRules.detectType(Uint8List(0)), isNull);
    });

    test('an image picker accepts only JPG/PNG up to 10 MB', () {
      expect(validatePickedImage(testPngBytes).type, AttachmentType.png);

      final tooLarge = Uint8List(AttachmentRules.maxBytes + 1)
        ..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(
        () => validatePickedImage(tooLarge),
        throwsA(
          isA<DataException>().having(
            (e) => e.failure,
            'failure',
            DataFailure.fileTooLarge,
          ),
        ),
      );
      final exactly10Mb = Uint8List(AttachmentRules.maxBytes)
        ..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(validatePickedImage(exactly10Mb).type, AttachmentType.jpeg);

      expect(
        () => validatePickedImage(Uint8List.fromList(utf8.encode('%PDF-1.4'))),
        throwsA(
          isA<DataException>().having(
            (e) => e.failure,
            'failure',
            DataFailure.unsupportedFileType,
          ),
        ),
      );
    });

    test('picker errors map to the permission fallbacks (GAR-FR-07)', () {
      expect(
        mapImagePickerErrorCode(
          'camera_access_denied',
          ImageSourceOption.camera,
        ),
        DataFailure.cameraUnavailable,
      );
      expect(
        mapImagePickerErrorCode(
          'no_available_camera',
          ImageSourceOption.camera,
        ),
        DataFailure.cameraUnavailable,
      );
      expect(
        mapImagePickerErrorCode(
          'photo_access_denied',
          ImageSourceOption.gallery,
        ),
        DataFailure.galleryUnavailable,
      );
      expect(
        mapImagePickerErrorCode('other', ImageSourceOption.gallery),
        DataFailure.unknown,
      );
    });
  });

  test('Firestore error codes', () {
    expect(mapFirestoreErrorCode('unavailable'), DataFailure.network);
    expect(mapFirestoreErrorCode('deadline-exceeded'), DataFailure.network);
    expect(
      mapFirestoreErrorCode('permission-denied'),
      DataFailure.permissionDenied,
    );
    expect(
      mapFirestoreErrorCode('unauthenticated'),
      DataFailure.permissionDenied,
    );
    expect(mapFirestoreErrorCode('not-found'), DataFailure.notFound);
    expect(mapFirestoreErrorCode('internal'), DataFailure.unknown);
  });

  test('file service answers', () {
    expect(
      mapFileServiceError(401, 'invalid_token'),
      DataFailure.permissionDenied,
    );
    expect(mapFileServiceError(403, 'forbidden'), DataFailure.permissionDenied);
    expect(mapFileServiceError(404, 'not_found'), DataFailure.notFound);
    expect(
      mapFileServiceError(413, 'file_too_large'),
      DataFailure.fileTooLarge,
    );
    expect(mapFileServiceError(413, null), DataFailure.fileTooLarge);
    expect(
      mapFileServiceError(413, 'quota_exceeded'),
      DataFailure.storageQuotaExceeded,
    );
    expect(
      mapFileServiceError(415, 'unsupported_file_type'),
      DataFailure.unsupportedFileType,
    );
    expect(mapFileServiceError(500, null), DataFailure.fileStorageUnavailable);
    expect(mapFileServiceError(503, null), DataFailure.fileStorageUnavailable);
    expect(mapFileServiceError(409, 'already_exists'), DataFailure.unknown);
    expect(mapFileServiceError(400, null), DataFailure.unknown);
  });

  test('file transfers have their own, longer timeout', () {
    expect(fileTransferTimeout, const Duration(seconds: 120));
    expect(serverConfirmationTimeout, const Duration(seconds: 15));
    const config = SupabaseStorageConfig(url: 'https://example.supabase.co');
    expect(config.transferTimeout, fileTransferTimeout);
  });

  group('SupabaseFileStore (mock HTTP)', () {
    const config = SupabaseStorageConfig(
      url: 'https://example.supabase.co',
      publishableKey: 'publishable-key',
    );
    const functionUrl =
        'https://example.supabase.co/functions/v1/carcare-files';

    SupabaseFileStore store(
      MockClientHandler handler, {
      String? token = 'firebase-id-token',
      SupabaseStorageConfig c = config,
    }) => SupabaseFileStore(
      config: c,
      accessToken: () async => token,
      httpClient: MockClient(handler),
    );

    Matcher failsWith(DataFailure failure) => throwsA(
      isA<DataException>().having((e) => e.failure, 'failure', failure),
    );

    http.Response error(int status, String code) =>
        http.Response(jsonEncode({'error': code}), status);

    test(
      'uploads the bytes through the function with the Firebase token',
      () async {
        final requests = <http.Request>[];
        final s = store((request) async {
          requests.add(request);
          return http.Response(jsonEncode({'ok': true}), 201);
        });
        final attachment = testPngAttachment();
        await s.upload('users/u1/vehicles/v1/image/a.png', attachment);

        final request = requests.single;
        expect(request.method, 'POST');
        expect(request.url.toString().split('?').first, '$functionUrl/upload');
        expect(
          request.url.queryParameters['path'],
          'users/u1/vehicles/v1/image/a.png',
        );
        expect(request.headers['Authorization'], 'Bearer firebase-id-token');
        expect(request.headers['apikey'], 'publishable-key');
        expect(request.headers['Content-Type'], 'image/png');
        expect(request.bodyBytes, attachment.bytes);
      },
    );

    test('sends no apikey header when no publishable key is set', () async {
      final requests = <http.Request>[];
      final s = store((request) async {
        requests.add(request);
        return http.Response('{}', 201);
      }, c: const SupabaseStorageConfig(url: 'https://example.supabase.co/'));
      await s.upload('users/u1/a.png', testPngAttachment());
      expect(requests.single.headers.containsKey('apikey'), isFalse);
      expect(requests.single.url.path, '/functions/v1/carcare-files/upload');
    });

    test('downloads the bytes', () async {
      final s = store((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/functions/v1/carcare-files/download');
        expect(request.url.queryParameters['path'], 'users/u1/a.png');
        return http.Response.bytes(testPngBytes, 200);
      });
      expect(await s.download('users/u1/a.png'), testPngBytes);
    });

    test('deletes a file and a vehicle folder', () async {
      final calls = <String>[];
      final s = store((request) async {
        calls.add('${request.url.path} ${request.body}');
        expect(request.headers['Content-Type'], startsWith('application/json'));
        return http.Response('{"ok":true}', 200);
      });
      await s.delete('users/u1/a.png');
      await s.deleteFolder('users/u1/vehicles/v1/');
      expect(calls, [
        '/functions/v1/carcare-files/delete {"path":"users/u1/a.png"}',
        '/functions/v1/carcare-files/delete-folder '
            '{"folder":"users/u1/vehicles/v1"}',
      ]);
    });

    test('a rejected or expired token is permissionDenied', () async {
      final s = store((_) async => error(401, 'invalid_token'));
      await expectLater(
        s.upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.permissionDenied),
      );
    });

    test("another user's file is permissionDenied", () async {
      final s = store((_) async => error(403, 'forbidden'));
      await expectLater(
        s.download('users/u2/a.png'),
        failsWith(DataFailure.permissionDenied),
      );
    });

    test('oversized and unsupported files reported by the server', () async {
      await expectLater(
        store((_) async => error(413, 'file_too_large'))
            .upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.fileTooLarge),
      );
      await expectLater(
        store((_) async => error(415, 'unsupported_file_type'))
            .upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.unsupportedFileType),
      );
    });

    test('a storage outage is fileStorageUnavailable, never success', () async {
      final s = store((_) async => error(500, 'storage_error'));
      await expectLater(
        s.deleteFolder('users/u1/vehicles/v1'),
        failsWith(DataFailure.fileStorageUnavailable),
      );
    });

    test('a missing file is notFound', () async {
      final s = store((_) async => error(404, 'not_found'));
      await expectLater(
        s.download('users/u1/a.png'),
        failsWith(DataFailure.notFound),
      );
    });

    test('no network is reported as network, never as success', () async {
      final s = store((_) async => throw http.ClientException('offline'));
      await expectLater(
        s.download('users/u1/a.png'),
        failsWith(DataFailure.network),
      );
    });

    test('a full storage quota is storageQuotaExceeded', () async {
      final s = store(
        (_) async => http.Response(
          jsonEncode({
            'error': 'quota_exceeded',
            'limitBytes': 104857600,
            'usedBytes': 104000000,
            'requestedBytes': 900000,
          }),
          413,
        ),
      );
      await expectLater(
        s.upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.storageQuotaExceeded),
      );
    });

    test('a transfer that exceeds its timeout is aborted and reported as '
        'network, never as success', () async {
      final requests = <http.BaseRequest>[];
      final client = _HangingClient(requests);
      final s = SupabaseFileStore(
        config: const SupabaseStorageConfig(
          url: 'https://example.supabase.co',
          transferTimeout: Duration(milliseconds: 50),
        ),
        accessToken: () async => 'firebase-id-token',
        httpClient: client,
      );
      await expectLater(
        s.upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.network),
      );
      expect(requests.single, isA<http.Abortable>());
      await Future<void>.delayed(Duration.zero); // abort listeners
      expect(client.aborted, 1, reason: 'the upload request is cancelled');

      await expectLater(
        s.download('users/u1/a.png'),
        failsWith(DataFailure.network),
      );
      await Future<void>.delayed(Duration.zero); // abort listeners
      expect(client.aborted, 2);
    });

    test('transfers use the transfer timeout, deletions do not', () async {
      SupabaseFileStore slow(Duration transferTimeout) => SupabaseFileStore(
        config: SupabaseStorageConfig(
          url: 'https://example.supabase.co',
          transferTimeout: transferTimeout,
        ),
        accessToken: () async => 'firebase-id-token',
        httpClient: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          return http.Response('{"ok":true}', 201);
        }),
      );
      // Within the transfer timeout: succeeds.
      await slow(const Duration(seconds: 5))
          .upload('users/u1/a.png', testPngAttachment());
      // Beyond it: fails.
      await expectLater(
        slow(const Duration(milliseconds: 50))
            .upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.network),
      );
      // A deletion is bounded by serverConfirmationTimeout (15 s) instead,
      // so the short transfer timeout does not apply to it.
      await slow(const Duration(milliseconds: 50)).delete('users/u1/a.png');
    });

    test('a failed upload can be retried', () async {
      var calls = 0;
      final s = store((_) async {
        calls++;
        return calls == 1
            ? error(503, 'auth_unavailable')
            : http.Response('{"ok":true}', 201);
      });
      await expectLater(
        s.upload('users/u1/a.png', testPngAttachment()),
        failsWith(DataFailure.fileStorageUnavailable),
      );
      await s.upload('users/u1/b.png', testPngAttachment());
      expect(calls, 2);
    });

    test('without a signed-in user nothing is sent', () async {
      var calls = 0;
      final s = store((_) async {
        calls++;
        return http.Response('{}', 200);
      }, token: null);
      await expectLater(
        s.deleteFolder('users/u1/vehicles/v1'),
        failsWith(DataFailure.permissionDenied),
      );
      expect(calls, 0);
    });

    test('rejects a file above 10 MB before uploading', () async {
      var calls = 0;
      final s = store((_) async {
        calls++;
        return http.Response('{}', 201);
      });
      final big = PickedAttachment(
        bytes: Uint8List(AttachmentRules.maxBytes + 1),
        type: AttachmentType.jpeg,
      );
      await expectLater(
        s.upload('users/u1/a.jpg', big),
        failsWith(DataFailure.fileTooLarge),
      );
      expect(calls, 0);
    });
  });
}

/// Never answers; counts requests whose abort trigger fired.
class _HangingClient extends http.BaseClient {
  _HangingClient(this.requests);

  final List<http.BaseRequest> requests;
  int aborted = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    final result = Completer<http.StreamedResponse>();
    if (request case http.Abortable(:final abortTrigger?)) {
      abortTrigger.then((_) {
        aborted++;
        result.completeError(http.RequestAbortedException(request.url));
      });
    }
    return result.future;
  }
}

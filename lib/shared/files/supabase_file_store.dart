import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/data_failure.dart';
import 'attachment.dart';
import 'file_store.dart';

/// Connection settings for the CarCare file service: the `carcare-files`
/// Supabase Edge Function (supabase/functions/carcare-files).
///
/// Only public values. The app never receives a Supabase service-role key or
/// a storage URL: the function verifies the user's Firebase ID token on the
/// server and reaches the private bucket itself.
class SupabaseStorageConfig {
  const SupabaseStorageConfig({
    required this.url,
    this.publishableKey,
    this.functionName = defaultFunctionName,
    this.transferTimeout = fileTransferTimeout,
  });

  static const String defaultFunctionName = 'carcare-files';

  /// Supabase project URL, e.g. `https://<project>.supabase.co`.
  final String url;

  /// Optional publishable (anon) key, sent as `apikey`. It grants nothing
  /// by itself: the bucket has no policy for client roles.
  final String? publishableKey;

  final String functionName;

  /// Limit for one upload or download ([fileTransferTimeout] by default).
  /// Deletions use [serverConfirmationTimeout].
  final Duration transferTimeout;

  /// Base URL of the function's actions.
  Uri get functionUri => Uri.parse(
    '${url.endsWith('/') ? url.substring(0, url.length - 1) : url}'
    '/functions/v1/$functionName',
  );
}

/// [FileStore] backed by the `carcare-files` Edge Function.
///
/// Every request carries the signed-in user's Firebase ID token. The
/// function verifies it and allows access only below `users/{uid}/` of that
/// user; files stay in a private bucket and are streamed through the
/// function, so no public or signed URL is ever created.
class SupabaseFileStore implements FileStore {
  SupabaseFileStore({
    required this._config,
    required this._accessToken,
    this._httpClient,
  });

  final SupabaseStorageConfig _config;
  final Future<String?> Function() _accessToken;

  /// Injected in tests; `null` uses a client per request.
  final http.Client? _httpClient;

  @override
  Future<void> upload(String path, PickedAttachment attachment) =>
      _run('upload', _config.transferTimeout, (abort) async {
        if (attachment.bytes.length > AttachmentRules.maxBytes) {
          throw const DataException(DataFailure.fileTooLarge);
        }
        await _send(
          'POST',
          'upload',
          abort,
          query: {'path': path},
          contentType: attachment.type.contentType,
          body: attachment.bytes,
        );
      });

  @override
  Future<Uint8List> download(String path) => _run(
    'download',
    _config.transferTimeout,
    (abort) => _send('GET', 'download', abort, query: {'path': path}),
  );

  @override
  Future<void> delete(String path) =>
      _run('delete', serverConfirmationTimeout, (abort) async {
        await _sendJson('delete', abort, {'path': path});
      });

  @override
  Future<void> deleteFolder(String folder) =>
      _run('deleteFolder', serverConfirmationTimeout, (abort) async {
        final prefix = folder.endsWith('/')
            ? folder.substring(0, folder.length - 1)
            : folder;
        await _sendJson('delete-folder', abort, {'folder': prefix});
      });

  Future<Uint8List> _sendJson(
    String action,
    Future<void> abort,
    Map<String, String> body,
  ) => _send(
    'POST',
    action,
    abort,
    contentType: 'application/json',
    body: utf8.encode(jsonEncode(body)),
  );

  /// Sends one request with a fresh token (Firebase ID tokens expire after
  /// one hour; `getIdToken()` refreshes them) and returns the body of a
  /// successful response. Any other status throws [_HttpStatus].
  ///
  /// Completing [abort] cancels the request, including a body that is
  /// still being sent, so a timed-out transfer does not go on in the
  /// background.
  Future<Uint8List> _send(
    String method,
    String action,
    Future<void> abort, {
    Map<String, String>? query,
    String? contentType,
    List<int>? body,
  }) async {
    final token = await _accessToken();
    if (token == null) throw const DataException(DataFailure.permissionDenied);

    final base = _config.functionUri;
    final request =
        http.AbortableRequest(
            method,
            base.replace(path: '${base.path}/$action', queryParameters: query),
            abortTrigger: abort,
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..followRedirects = false;
    final key = _config.publishableKey;
    if (key != null) request.headers['apikey'] = key;
    if (contentType != null) request.headers['Content-Type'] = contentType;
    if (body != null) request.bodyBytes = body;

    final client = _httpClient ?? http.Client();
    try {
      final response = await http.Response.fromStream(
        await client.send(request),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _HttpStatus(response.statusCode, _errorCode(response.bodyBytes));
      }
      return response.bodyBytes;
    } finally {
      if (_httpClient == null) client.close();
    }
  }

  /// The `error` code of a JSON error body, if there is one.
  static String? _errorCode(Uint8List body) {
    try {
      final decoded = jsonDecode(utf8.decode(body));
      final code = decoded is Map ? decoded['error'] : null;
      return code is String ? code : null;
    } on FormatException {
      return null;
    }
  }

  /// Runs [action] within [timeout]. When the time is up, the request is
  /// aborted (not left running) and the operation fails with
  /// [DataFailure.network]; it is never reported as successful.
  Future<T> _run<T>(
    String operation,
    Duration timeout,
    Future<T> Function(Future<void> abort) action,
  ) async {
    final abort = Completer<void>();
    try {
      return await action(abort.future).timeout(
        timeout,
        onTimeout: () {
          abort.complete();
          throw TimeoutException(operation, timeout);
        },
      );
    } on DataException {
      rethrow;
    } on _HttpStatus catch (e) {
      _log(operation, 'status=${e.statusCode} error=${e.code}');
      throw DataException(mapFileServiceError(e.statusCode, e.code));
    } on TimeoutException {
      _log(operation, 'timeout');
      throw const DataException(DataFailure.network);
    } on SocketException {
      _log(operation, 'socket');
      throw const DataException(DataFailure.network);
    } on http.ClientException {
      // Not sent, connection dropped, or aborted.
      _log(operation, 'client');
      throw const DataException(DataFailure.network);
    } on Exception catch (e) {
      _log(operation, e.runtimeType.toString());
      throw const DataException(DataFailure.unknown);
    } finally {
      // Releases a request that is still open after an error.
      if (!abort.isCompleted) abort.complete();
    }
  }

  /// Debug builds only. Never logs paths (they contain the uid) or tokens.
  static void _log(String operation, String details) {
    if (!kDebugMode) return;
    debugPrint('[CarCare][files] $operation failed: $details');
  }
}

class _HttpStatus implements Exception {
  const _HttpStatus(this.statusCode, this.code);
  final int statusCode;

  /// The function's `error` code, such as `quota_exceeded`.
  final String? code;
}

/// Maps an answer of the `carcare-files` function (HTTP status and `error`
/// code) to a [DataFailure]. Pure function, unit-tested without a server.
DataFailure mapFileServiceError(int statusCode, String? code) =>
    switch (statusCode) {
      401 || 403 => DataFailure.permissionDenied,
      404 => DataFailure.notFound,
      413 when code == 'quota_exceeded' => DataFailure.storageQuotaExceeded,
      413 => DataFailure.fileTooLarge,
      415 => DataFailure.unsupportedFileType,
      // Storage, quota database or token keys temporarily unreachable.
      500 || 502 || 503 || 504 => DataFailure.fileStorageUnavailable,
      _ => DataFailure.unknown,
    };

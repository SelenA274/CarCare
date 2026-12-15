import 'dart:io';
import 'dart:typed_data';

import '../data/data_failure.dart';
import 'attachment.dart';
import 'file_store.dart';

/// [FileStore] in the app's private folder on the device, for DEBUG builds
/// of QA only (`USE_DEVICE_FILE_STORE`, refused in production and release
/// builds by the environment guard): lets invoice scanning be tested before
/// the QA file service exists. Files stay on this device, are readable by
/// this app only, and are removed with the app. Paths are the same as in
/// the real file service.
class DeviceFileStore implements FileStore {
  DeviceFileStore(this._root);

  final Directory _root;

  File _file(String path) {
    // Same shape as the file service accepts: no "..", no absolute paths.
    if (path.startsWith('/') || path.split('/').contains('..')) {
      throw const DataException(DataFailure.permissionDenied);
    }
    return File('${_root.path}/$path');
  }

  @override
  Future<void> upload(String path, PickedAttachment attachment) async {
    final file = _file(path);
    if (await file.exists()) throw const DataException(DataFailure.unknown);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(attachment.bytes, flush: true);
  }

  @override
  Future<Uint8List> download(String path) async {
    final file = _file(path);
    if (!await file.exists()) throw const DataException(DataFailure.notFound);
    return file.readAsBytes();
  }

  @override
  Future<void> delete(String path) async {
    final file = _file(path);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> deleteFolder(String folder) async {
    if (folder.startsWith('/') || folder.split('/').contains('..')) {
      throw const DataException(DataFailure.permissionDenied);
    }
    final dir = Directory('${_root.path}/$folder');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

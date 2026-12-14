import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../data/data_failure.dart';
import 'attachment.dart';

/// Opens a downloaded attachment (a PDF) in an app on the device.
abstract interface class FileOpener {
  /// Opens [bytes] of [type]. Throws a `DataException` with
  /// [DataFailure.noAppToOpenFile] when no app can show it.
  Future<void> open(Uint8List bytes, AttachmentType type);
}

/// [FileOpener] that writes the file to the app's private cache and hands
/// it to the system viewer.
///
/// Only the app's own cache directory is used (deleted by the system when
/// space is needed, and removed with the app); earlier copies are removed
/// each time, so at most one document stays cached. No public URL is
/// created.
class DeviceFileOpener implements FileOpener {
  static const String _folderName = 'carcare_open';

  @override
  Future<void> open(Uint8List bytes, AttachmentType type) async {
    final OpenResult result;
    try {
      final cache = await getTemporaryDirectory();
      final folder = Directory('${cache.path}/$_folderName');
      if (await folder.exists()) await folder.delete(recursive: true);
      await folder.create(recursive: true);
      final name = 'attachment_${Random().nextInt(1 << 32)}.${type.extension}';
      final file = File('${folder.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      result = await OpenFilex.open(file.path, type: type.contentType);
    } on Exception {
      throw const DataException(DataFailure.unknown);
    }
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.noAppToOpen:
        throw const DataException(DataFailure.noAppToOpenFile);
      case ResultType.permissionDenied:
        throw const DataException(DataFailure.filesUnavailable);
      case ResultType.fileNotFound:
      case ResultType.error:
        throw const DataException(DataFailure.unknown);
    }
  }
}

import 'dart:async';
import 'dart:typed_data';

import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/files/file_store.dart';

/// A valid 1×1 PNG.
final Uint8List testPngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

PickedAttachment testPngAttachment() =>
    PickedAttachment(bytes: testPngBytes, type: AttachmentType.png);

/// In-memory [FileStore].
class FakeFileStore implements FileStore {
  final Map<String, Uint8List> files = {};
  DataFailure? uploadFailure;
  DataFailure? downloadFailure;
  DataFailure? deleteFolderFailure;
  int uploadCalls = 0;
  final List<String> deletedFolders = [];
  final List<String> deletedFiles = [];

  @override
  Future<void> upload(String path, PickedAttachment attachment) async {
    uploadCalls++;
    if (uploadFailure != null) throw DataException(uploadFailure!);
    if (files.containsKey(path)) throw StateError('overwrite: $path');
    files[path] = attachment.bytes;
  }

  @override
  Future<Uint8List> download(String path) async {
    if (downloadFailure != null) throw DataException(downloadFailure!);
    final bytes = files[path];
    if (bytes == null) throw const DataException(DataFailure.notFound);
    return bytes;
  }

  @override
  Future<void> delete(String path) async {
    deletedFiles.add(path);
    files.remove(path);
  }

  @override
  Future<void> deleteFolder(String folder) async {
    if (deleteFolderFailure != null) throw DataException(deleteFolderFailure!);
    deletedFolders.add(folder);
    files.removeWhere((path, _) => path.startsWith('$folder/'));
  }
}

/// [AttachmentPicker] returning a prepared result.
class FakeAttachmentPicker implements AttachmentPicker {
  FakeAttachmentPicker({this.supportsCamera = true});

  @override
  bool supportsCamera;

  /// Returned by the next pick; `null` means the user cancelled.
  PickedAttachment? result;

  /// Thrown by the next pick instead.
  DataFailure? failure;
  final List<ImageSourceOption> requests = [];

  @override
  Future<PickedAttachment?> pickImage(ImageSourceOption source) async {
    requests.add(source);
    if (failure != null) throw DataException(failure!);
    return result;
  }

  /// Number of document picks (files: JPG, PNG or PDF).
  int fileRequests = 0;

  @override
  Future<PickedAttachment?> pickFile() async {
    fileRequests++;
    if (failure != null) throw DataException(failure!);
    return result;
  }
}

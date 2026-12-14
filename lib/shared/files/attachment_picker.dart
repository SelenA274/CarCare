import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/data_failure.dart';
import 'attachment.dart';

/// Where the user takes an image from (GAR-FR-07: camera or gallery).
enum ImageSourceOption { camera, gallery }

/// Lets the user take or choose an image on the device.
abstract interface class AttachmentPicker {
  /// Whether this device can take a photo. When it cannot, only the gallery
  /// is offered (GAR-FR-07).
  bool get supportsCamera;

  /// Returns the validated image, or `null` when the user cancels.
  ///
  /// Throws a `DataException` with [DataFailure.cameraUnavailable] or
  /// [DataFailure.galleryUnavailable] when permission is denied,
  /// [DataFailure.fileTooLarge] above 10 MB and
  /// [DataFailure.unsupportedFileType] for anything but JPG or PNG.
  Future<PickedAttachment?> pickImage(ImageSourceOption source);

  /// Lets the user choose a JPG, PNG or PDF from the device's files
  /// (MNT-FR-04: one attachment, JPG/PNG/PDF up to 10 MB). Returns `null`
  /// when the user cancels.
  ///
  /// Throws a `DataException` with [DataFailure.fileTooLarge] above 10 MB,
  /// [DataFailure.unsupportedFileType] for any other content and
  /// [DataFailure.filesUnavailable] when the files cannot be opened.
  Future<PickedAttachment?> pickFile();
}

/// Validates a picked file against the shared file rules (NFR-16): JPG,
/// PNG or PDF detected from the content, at most 10 MB.
PickedAttachment validatePickedFile(Uint8List bytes, {String? name}) {
  if (bytes.length > AttachmentRules.maxBytes) {
    throw const DataException(DataFailure.fileTooLarge);
  }
  final type = AttachmentRules.detectType(bytes);
  if (type == null) {
    throw const DataException(DataFailure.unsupportedFileType);
  }
  return PickedAttachment(bytes: bytes, type: type, name: name);
}

/// Validates picked bytes against the shared file rules (NFR-16). Only
/// images are accepted by an image picker.
PickedAttachment validatePickedImage(Uint8List bytes) {
  if (bytes.length > AttachmentRules.maxBytes) {
    throw const DataException(DataFailure.fileTooLarge);
  }
  final type = AttachmentRules.detectType(bytes);
  if (type == null || !type.isImage) {
    throw const DataException(DataFailure.unsupportedFileType);
  }
  return PickedAttachment(bytes: bytes, type: type);
}

/// [AttachmentPicker] using the platform camera and photo picker.
///
/// Images are scaled down and re-encoded on the device, so typical photos
/// stay far below the 10 MB limit and HEIC photos arrive as JPEG.
class DeviceAttachmentPicker implements AttachmentPicker {
  DeviceAttachmentPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const double _maxDimension = 2048;
  static const int _quality = 85;

  @override
  bool get supportsCamera => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<PickedAttachment?> pickImage(ImageSourceOption source) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source == ImageSourceOption.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: _maxDimension,
        maxHeight: _maxDimension,
        imageQuality: _quality,
        requestFullMetadata: false,
      );
    } on PlatformException catch (e) {
      throw DataException(mapImagePickerErrorCode(e.code, source));
    }
    if (file == null) return null;
    return validatePickedImage(await file.readAsBytes());
  }

  /// Extensions offered by the system file chooser. The real type is
  /// still checked from the content after picking.
  static const List<String> _documentExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  @override
  Future<PickedAttachment?> pickFile() async {
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: _documentExtensions,
      );
    } on PlatformException {
      throw const DataException(DataFailure.filesUnavailable);
    }
    if (file == null) return null;
    // Checked before reading, so a huge file is never loaded into memory.
    final length = await file.length();
    if (length != null && length > AttachmentRules.maxBytes) {
      throw const DataException(DataFailure.fileTooLarge);
    }
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on Exception {
      throw const DataException(DataFailure.filesUnavailable);
    }
    return validatePickedFile(bytes, name: file.name);
  }
}

/// Maps an image_picker platform error code to a [DataFailure].
DataFailure mapImagePickerErrorCode(String code, ImageSourceOption source) =>
    switch (code) {
      'camera_access_denied' ||
      'no_available_camera' => DataFailure.cameraUnavailable,
      'photo_access_denied' => DataFailure.galleryUnavailable,
      _ =>
        source == ImageSourceOption.camera
            ? DataFailure.cameraUnavailable
            : DataFailure.unknown,
    };

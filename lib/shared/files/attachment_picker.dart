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

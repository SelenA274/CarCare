import 'dart:typed_data';

/// File types allowed for attachments (NFR-16: JPG, PNG or PDF).
enum AttachmentType {
  jpeg('image/jpeg', 'jpg'),
  png('image/png', 'png'),
  pdf('application/pdf', 'pdf');

  const AttachmentType(this.contentType, this.extension);

  final String contentType;
  final String extension;

  bool get isImage => this != pdf;

  /// The type stored under [extension] ("jpg", "png", "pdf"), or `null`.
  static AttachmentType? fromExtension(Object? extension) {
    for (final type in values) {
      if (type.extension == extension) return type;
    }
    return null;
  }
}

/// A file chosen by the user and validated, not yet uploaded.
class PickedAttachment {
  const PickedAttachment({required this.bytes, required this.type, this.name});

  final Uint8List bytes;
  final AttachmentType type;

  /// The file name shown to the user (documents picked from files), or
  /// `null` for photos.
  final String? name;
}

/// Shared file rules for every feature that stores files
/// (GAR-FR-07, MNT-FR-04/05, INV-FR-01/02 all refer to NFR-16).
abstract final class AttachmentRules {
  /// NFR-16: at most 10 MB per file.
  static const int maxBytes = 10 * 1024 * 1024;

  /// Detects the real file type from the first bytes, so a renamed file
  /// cannot bypass the type check. Returns `null` for any other type.
  static AttachmentType? detectType(Uint8List bytes) {
    bool startsWith(List<int> signature) {
      if (bytes.length < signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[i] != signature[i]) return false;
      }
      return true;
    }

    if (startsWith(const [0xFF, 0xD8, 0xFF])) return AttachmentType.jpeg;
    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return AttachmentType.png;
    }
    if (startsWith(const [0x25, 0x50, 0x44, 0x46, 0x2D])) {
      return AttachmentType.pdf; // "%PDF-"
    }
    return null;
  }
}

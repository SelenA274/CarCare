import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../shared/files/attachment.dart';
import '../../vehicles/domain/vehicle_storage_paths.dart';

/// Review state of a scanned invoice (INV-FR-06, master PRD §11 Invoice):
/// pending until the user confirms (approved) or cancels (rejected).
enum InvoiceReviewStatus { pending, approved, rejected }

/// The stored invoice file: JPG, PNG or PDF up to 10 MB (INV-FR-02), in
/// private, owner-only storage (INV-FR-12).
@immutable
class InvoiceFile {
  const InvoiceFile({
    required this.path,
    required this.type,
    required this.sizeBytes,
    this.name,
  });

  /// Storage path; never a URL.
  final String path;
  final AttachmentType type;
  final int sizeBytes;

  /// Original file name for documents, `null` for photos.
  final String? name;

  @override
  bool operator ==(Object other) =>
      other is InvoiceFile &&
      other.path == path &&
      other.type == type &&
      other.sizeBytes == sizeBytes &&
      other.name == name;

  @override
  int get hashCode => Object.hash(path, type, sizeBytes, name);
}

/// Storage layout of invoice files.
abstract final class InvoiceStoragePaths {
  /// Whether [path] is a file of exactly this invoice, in the layout of
  /// [newFilePath] with [type]'s extension (the same check as
  /// `firestore.rules`). A path that points anywhere else is never
  /// downloaded.
  static bool isFileOf(
    String path, {
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required AttachmentType type,
  }) {
    final folder = 'users/$ownerId/vehicles/$vehicleId/invoices/$invoiceId/';
    if (!path.startsWith(folder)) return false;
    return RegExp('^[A-Za-z0-9]{20}\\.${type.extension}\$')
        .hasMatch(path.substring(folder.length));
  }

  /// A new, unique path for an invoice file inside the vehicle's folder
  /// (so deleting the vehicle removes it, GAR-FR-09):
  /// `users/{uid}/vehicles/{vehicleId}/invoices/{invoiceId}/{20 chars}.ext`.
  static String newFilePath(
    String ownerId,
    String vehicleId,
    String invoiceId,
    AttachmentType type, {
    Random? random,
  }) {
    const alphabet =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final r = random ?? Random.secure();
    final name = String.fromCharCodes(
      List.generate(20, (_) => alphabet.codeUnitAt(r.nextInt(alphabet.length))),
    );
    return '${VehicleStoragePaths.vehicleFolder(ownerId, vehicleId)}'
        '/invoices/$invoiceId/$name.${type.extension}';
  }
}

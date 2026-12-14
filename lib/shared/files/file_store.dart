import 'dart:typed_data';

import 'attachment.dart';

/// Private, owner-only file storage (vehicle images now; maintenance and
/// invoice files later).
///
/// Paths always start with `users/{uid}/`, and the backend allows each
/// signed-in user to access only their own folder. Implementations never
/// create public URLs: files are read as bytes by the signed-in owner.
///
/// Every method throws a `DataException` on failure.
abstract interface class FileStore {
  /// Uploads [attachment] to [path]. Never overwrites an existing object,
  /// so a replaced file always gets a new path.
  Future<void> upload(String path, PickedAttachment attachment);

  /// Downloads the file at [path].
  Future<Uint8List> download(String path);

  /// Deletes the file at [path]. Succeeds if it does not exist.
  Future<void> delete(String path);

  /// Deletes every file under [folder] (recursively). Succeeds if the
  /// folder is empty or missing.
  Future<void> deleteFolder(String folder);
}

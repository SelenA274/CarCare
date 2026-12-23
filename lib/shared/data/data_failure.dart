/// Provider-independent failures of data operations (Firestore, file
/// storage, device pickers).
///
/// The presentation layer only knows these values, never raw Firebase or
/// Supabase errors, so messages stay localized and never leak internal
/// details (PRD NFR-12). Shared by every feature that stores data.
enum DataFailure {
  /// No connection, or the server did not confirm the operation within
  /// [serverConfirmationTimeout] (GAR-NFR-07). The operation is reported as
  /// not saved and can be retried.
  network,

  /// The server rejected the request: not signed in, or not the owner of
  /// the record (GAR-FR-10, GAR-AC-09).
  permissionDenied,

  /// The record no longer exists (for example, deleted on another device).
  notFound,

  /// The record is in a state that does not allow this change, for example
  /// an archived vehicle (archived vehicles are read-only).
  notAllowedInCurrentState,

  /// A new refuel or charge does not fit the vehicle's type, for example
  /// after the type was changed on another device (FUEL-FR-11).
  notAllowedForVehicleType,

  /// The file is larger than the PRD limit (NFR-16: 10 MB).
  fileTooLarge,

  /// The file is not JPG, PNG or PDF (NFR-16), or not allowed here.
  unsupportedFileType,

  /// Camera permission was denied, or no camera is available. The user can
  /// choose from the gallery or continue without an image (GAR §9.3).
  cameraUnavailable,

  /// Photo-library permission was denied. The user can continue without an
  /// image (GAR §9.3).
  galleryUnavailable,

  /// The device's files could not be opened (no permission or no file
  /// app). The record can still be saved without an attachment
  /// (MNT §9.3).
  filesUnavailable,

  /// No app on the device can open this document.
  noAppToOpenFile,

  /// File storage is not configured in this build, or the file service
  /// is temporarily unavailable, so files cannot be uploaded, shown or
  /// deleted.
  fileStorageUnavailable,

  /// The user's total file storage (100 MB by default) is full. Deleting
  /// files or vehicles frees space.
  storageQuotaExceeded,

  /// Anything else. Shown as a generic, retryable message.
  unknown,
}

/// Thrown by repositories and services when a data operation fails.
class DataException implements Exception {
  const DataException(this.failure);

  final DataFailure failure;

  @override
  String toString() => 'DataException($failure)';
}

/// How long an operation may wait for the server before it is reported as
/// failed and offered for retry.
///
/// GAR-NFR-07 states 15 s as a PROPOSED target; it is a client-side limit
/// here, not a measured result.
const Duration serverConfirmationTimeout = Duration(seconds: 15);

/// How long one file upload or download may take before it is aborted and
/// reported as failed (network), with retry.
///
/// Separate from [serverConfirmationTimeout], which is for saving data: a
/// 10 MB file needs about 84 s at 1 Mbit/s, a slow but common mobile
/// upload speed. 120 s allows files up to 10 MB at about 0.75 Mbit/s and
/// still ends before Supabase's 150 s request limits (request idle timeout;
/// wall-clock limit on the Free plan), so the app, not the platform,
/// decides when a transfer has failed. Set per environment through
/// `SupabaseStorageConfig.transferTimeout` (lib/app/environment/).
const Duration fileTransferTimeout = Duration(seconds: 120);

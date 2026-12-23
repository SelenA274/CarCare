import '../../l10n/app_localizations.dart';
import '../data/data_failure.dart';

/// Localized text for data failures (PRD NFR-12, NFR-17).
extension DataMessages on AppLocalizations {
  String dataFailureMessage(DataFailure failure) => switch (failure) {
    DataFailure.network => dataErrorNetwork,
    DataFailure.permissionDenied => dataErrorPermission,
    DataFailure.notFound => dataErrorNotFound,
    DataFailure.notAllowedInCurrentState => dataErrorNotAllowed,
    DataFailure.notAllowedForVehicleType => dataErrorVehicleType,
    DataFailure.fileTooLarge => dataErrorFileTooLarge,
    DataFailure.unsupportedFileType => dataErrorUnsupportedFile,
    DataFailure.cameraUnavailable => dataErrorCamera,
    DataFailure.galleryUnavailable => dataErrorGallery,
    DataFailure.filesUnavailable => dataErrorFiles,
    DataFailure.noAppToOpenFile => dataErrorNoAppToOpen,
    DataFailure.fileStorageUnavailable => dataErrorFileStorage,
    DataFailure.storageQuotaExceeded => dataErrorStorageQuota,
    DataFailure.unknown => errorUnknown,
  };
}

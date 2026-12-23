import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/files/attachment.dart';
import '../../../shared/files/attachment_picker.dart';
import '../../../shared/files/file_store.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_repository.dart';
import '../domain/vehicle_storage_paths.dart';

/// State and actions of SCR-04, adding or editing a vehicle
/// (GAR-FR-01, GAR-FR-06, GAR-FR-07, GAR-FR-11).
///
/// Field values live in the form; this controller owns the image choice
/// and saving. A failed save keeps everything, so the user can retry
/// (GAR-AC-10). The vehicle id is chosen once, so retries and repeated taps
/// never create a second vehicle (GAR-NFR-05).
class VehicleFormController extends ChangeNotifier {
  VehicleFormController({
    required this._repository,
    required this._fileStore,
    required this._picker,
    required this.ownerId,
    this.existing,
  }) : vehicleId = existing?.id ?? _repository.newVehicleId(ownerId);

  final VehicleRepository _repository;

  /// `null` when file storage is not configured in this build.
  final FileStore? _fileStore;
  final AttachmentPicker _picker;
  final String ownerId;

  /// The vehicle being edited, or `null` when adding.
  final Vehicle? existing;

  /// Kept for every save attempt of this form.
  final String vehicleId;

  PickedAttachment? _pickedImage;
  String? _uploadedImagePath;

  /// An image uploaded by this form whose save the server has not
  /// confirmed. Removed when the form discards it (see
  /// [_discardUnconfirmedUpload]), so an abandoned upload does not stay in
  /// storage and count toward the user's quota.
  String? _unconfirmedUpload;
  Future<void> _cleanup = Future<void>.value();
  DataFailure? _imageFailure;
  bool _isPickingImage = false;

  bool _isSaving = false;
  DataFailure? _saveFailure;
  bool _imageUploadFailed = false;
  bool _isDisposed = false;

  bool get isEditing => existing != null;

  /// Whether images can be added in this build (file storage configured).
  bool get canAddImage => _fileStore != null;

  /// Whether the camera option is offered (GAR-FR-07: otherwise gallery).
  bool get supportsCamera => _picker.supportsCamera;

  /// The new image chosen in this form, not yet saved.
  PickedAttachment? get pickedImage => _pickedImage;

  /// Path of the image already saved for the vehicle being edited.
  String? get savedImagePath => existing?.imagePath;

  /// The last problem taking or choosing an image, or `null`.
  DataFailure? get imageFailure => _imageFailure;
  bool get isPickingImage => _isPickingImage;

  bool get isSaving => _isSaving;

  /// The last save failure, or `null`.
  DataFailure? get saveFailure => _saveFailure;

  /// True when the last save stopped because the image could not be
  /// uploaded (nothing was saved; GAR-AC-06).
  bool get imageUploadFailed => _imageUploadFailed;

  /// Takes or chooses an image (GAR-FR-07). Cancelling changes nothing.
  Future<void> pickImage(ImageSourceOption source) async {
    if (_isPickingImage || _isSaving || !canAddImage) return;
    _isPickingImage = true;
    _imageFailure = null;
    _notify();
    try {
      final picked = await _picker.pickImage(source);
      if (picked != null) {
        _discardUnconfirmedUpload();
        _pickedImage = picked;
        _uploadedImagePath = null;
        _imageUploadFailed = false;
      }
    } on DataException catch (e) {
      _imageFailure = e.failure;
    } catch (_) {
      _imageFailure = DataFailure.unknown;
    } finally {
      _isPickingImage = false;
      _notify();
    }
  }

  /// Drops the image chosen in this form, so the vehicle can be saved
  /// without it (GAR §9.3: continue without an image).
  void removePickedImage() {
    if (_isSaving) return;
    _discardUnconfirmedUpload();
    _pickedImage = null;
    _uploadedImagePath = null;
    _imageFailure = null;
    _imageUploadFailed = false;
    _notify();
  }

  void clearImageFailure() {
    if (_imageFailure == null) return;
    _imageFailure = null;
    _notify();
  }

  /// Saves [details]. Returns `true` only after the server confirmed it.
  ///
  /// A new image is uploaded first and the vehicle is saved afterwards, so
  /// a saved vehicle never points to a missing file. Calls made while a
  /// save is running are ignored.
  Future<bool> save(VehicleDetails details) async {
    if (_isSaving) return false;
    _isSaving = true;
    _saveFailure = null;
    _imageUploadFailed = false;
    _notify();

    try {
      final imagePath = await _uploadPickedImage() ?? existing?.imagePath;
      if (existing == null) {
        await _repository.saveNewVehicle(
          ownerId: ownerId,
          vehicleId: vehicleId,
          details: details,
          imagePath: imagePath,
        );
      } else {
        await _repository.updateVehicle(
          ownerId: ownerId,
          vehicleId: vehicleId,
          details: details,
          imagePath: imagePath,
        );
      }
      _unconfirmedUpload = null; // Saved: the vehicle now points to it.
      _removeReplacedImage(imagePath);
      return true;
    } on DataException catch (e) {
      _saveFailure = e.failure;
      return false;
    } catch (_) {
      _saveFailure = DataFailure.unknown;
      return false;
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  /// Uploads the picked image once; a retry reuses the uploaded file.
  Future<String?> _uploadPickedImage() async {
    final picked = _pickedImage;
    if (picked == null) return null;
    final uploaded = _uploadedImagePath;
    if (uploaded != null) return uploaded;

    final fileStore = _fileStore;
    if (fileStore == null) {
      _imageUploadFailed = true;
      throw const DataException(DataFailure.fileStorageUnavailable);
    }
    final path = VehicleStoragePaths.newImagePath(
      ownerId,
      vehicleId,
      picked.type,
    );
    try {
      await fileStore.upload(path, picked);
    } on DataException {
      _imageUploadFailed = true;
      rethrow;
    }
    _uploadedImagePath = path;
    _unconfirmedUpload = path;
    return path;
  }

  /// After a replacement, the previous image is no longer referenced.
  /// Removing it is best effort: if it fails, the file is still removed
  /// with the vehicle's folder when the vehicle is deleted.
  void _removeReplacedImage(String? currentPath) {
    final previous = existing?.imagePath;
    final fileStore = _fileStore;
    if (previous == null || previous == currentPath || fileStore == null) {
      return;
    }
    unawaited(fileStore.delete(previous).catchError((Object _) {}));
  }

  /// Deletes the unconfirmed upload, best effort, when the form no longer
  /// uses it (another image picked, image removed, form left).
  ///
  /// A save that failed may still have reached the server (for example
  /// after a timeout), so the file is deleted only when a server read shows
  /// that the vehicle does not point to it. If that cannot be confirmed,
  /// the file is kept; it is removed with the vehicle's folder when the
  /// vehicle is deleted.
  void _discardUnconfirmedUpload() {
    final path = _unconfirmedUpload;
    final fileStore = _fileStore;
    _unconfirmedUpload = null;
    if (path == null || fileStore == null) return;
    _cleanup = _cleanup.then((_) => _deleteIfUnreferenced(fileStore, path));
  }

  Future<void> _deleteIfUnreferenced(FileStore fileStore, String path) async {
    try {
      final vehicles = await _repository.fetchVehicles(ownerId);
      final referenced = vehicles.any(
        (v) => v.id == vehicleId && v.imagePath == path,
      );
      if (!referenced) await fileStore.delete(path);
    } catch (_) {
      // Best effort: the file stays and is removed with the vehicle folder.
    }
  }

  /// Completes when every clean-up started so far has finished.
  @visibleForTesting
  Future<void> get pendingCleanup => _cleanup;

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    // Leaving while a save runs is not possible in the form; if it ever
    // happens, the upload is kept rather than deleted under a save.
    if (!_isSaving) _discardUnconfirmedUpload();
    super.dispose();
  }
}

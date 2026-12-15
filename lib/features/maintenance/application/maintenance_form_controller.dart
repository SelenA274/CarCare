import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/files/attachment.dart';
import '../../../shared/files/attachment_picker.dart';
import '../../../shared/files/file_store.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_repository.dart';
import '../domain/maintenance_rules.dart';

/// What the user chose to do with the attachment in this form.
enum AttachmentChoice {
  /// Keep what the record already has (nothing, or the saved file).
  keep,

  /// A new file was picked and will be uploaded on save.
  replace,

  /// The saved file will be removed from the record on save.
  remove,
}

/// Where the user takes an attachment from.
enum AttachmentSource { camera, gallery, files }

/// Saves a new record in place of [MaintenanceRepository.saveRecord], in
/// one write together with something else: completing a next-service
/// reminder (REM-FR-05). Same retry rules: [recordId] stays the same.
typedef MaintenanceSaveAction = Future<void> Function({
  required String recordId,
  required MaintenanceDetails details,
  MaintenanceAttachment? attachment,
});

/// State and actions of the maintenance record form (MNT-FR-01 … 06).
///
/// Field values live in the form; this controller owns the attachment and
/// saving. A failed save keeps everything for retry (MNT-FR-10), and the
/// record id is chosen once, so retries and double taps never create a
/// second record (NFR-09).
///
/// Attachments (MNT-FR-04/05): the file is uploaded first and the record is
/// saved afterwards, so a saved record never points to a missing file and
/// never shows a file that failed to upload. A retry reuses a file that
/// was already uploaded.
class MaintenanceFormController extends ChangeNotifier {
  MaintenanceFormController({
    required this._repository,
    required this._fileStore,
    required this._picker,
    required this.ownerId,
    required this.vehicleId,
    this.existing,
    this.saveNew,
  }) : recordId = existing?.id ?? _repository.newRecordId(ownerId, vehicleId);

  final MaintenanceRepository _repository;

  /// `null` when file storage is not configured in this build.
  final FileStore? _fileStore;
  final AttachmentPicker _picker;
  final String ownerId;
  final String vehicleId;

  /// The record being edited, or `null` when adding.
  final MaintenanceRecord? existing;

  /// Saves a new record instead of the repository (not when editing).
  final MaintenanceSaveAction? saveNew;

  /// Kept for every save attempt of this form.
  final String recordId;

  AttachmentChoice _choice = AttachmentChoice.keep;
  PickedAttachment? _picked;
  MaintenanceAttachment? _uploaded;
  DataFailure? _attachmentFailure;
  bool _isPicking = false;

  bool _isSaving = false;
  DataFailure? _saveFailure;
  bool _uploadFailed = false;
  bool _isDisposed = false;

  bool get isEditing => existing != null;

  /// Whether files can be attached in this build.
  bool get canAttach => _fileStore != null;
  bool get supportsCamera => _picker.supportsCamera;

  AttachmentChoice get attachmentChoice => _choice;

  /// The newly picked file, not yet saved.
  PickedAttachment? get pickedAttachment => _picked;

  /// The file the record will have after saving with the current choice
  /// (the saved one), or `null`. A newly picked file is in
  /// [pickedAttachment].
  MaintenanceAttachment? get savedAttachment =>
      _choice == AttachmentChoice.keep ? existing?.attachment : null;

  DataFailure? get attachmentFailure => _attachmentFailure;
  bool get isPicking => _isPicking;
  bool get isSaving => _isSaving;
  DataFailure? get saveFailure => _saveFailure;

  /// True when the last save stopped because the attachment could not be
  /// uploaded: nothing was saved (MNT-FR-05, MNT-AC-04).
  bool get uploadFailed => _uploadFailed;

  Future<void> pick(AttachmentSource source) async {
    if (_isPicking || _isSaving || !canAttach) return;
    _isPicking = true;
    _attachmentFailure = null;
    _notify();
    try {
      final picked = switch (source) {
        AttachmentSource.camera => await _picker.pickImage(
          ImageSourceOption.camera,
        ),
        AttachmentSource.gallery => await _picker.pickImage(
          ImageSourceOption.gallery,
        ),
        AttachmentSource.files => await _picker.pickFile(),
      };
      if (picked != null) {
        _picked = picked;
        _uploaded = null;
        _uploadFailed = false;
        _choice = AttachmentChoice.replace;
      }
    } on DataException catch (e) {
      _attachmentFailure = e.failure;
    } catch (_) {
      _attachmentFailure = DataFailure.unknown;
    } finally {
      _isPicking = false;
      _notify();
    }
  }

  /// Removes the picked file, or marks the saved file for removal, so the
  /// record can be saved without an attachment.
  void removeAttachment() {
    if (_isSaving) return;
    _picked = null;
    _uploaded = null;
    _uploadFailed = false;
    _attachmentFailure = null;
    _choice = existing?.attachment == null
        ? AttachmentChoice.keep
        : AttachmentChoice.remove;
    _notify();
  }

  /// Saves [details]. Returns `true` only after the server confirmed it.
  Future<bool> save(MaintenanceDetails details) async {
    if (_isSaving) return false;
    _isSaving = true;
    _saveFailure = null;
    _uploadFailed = false;
    _notify();
    try {
      final attachment = switch (_choice) {
        AttachmentChoice.keep => existing?.attachment,
        AttachmentChoice.remove => null,
        AttachmentChoice.replace => await _uploadPicked(),
      };
      final saveNew = this.saveNew;
      if (saveNew != null && existing == null) {
        await saveNew(
          recordId: recordId,
          details: details,
          attachment: attachment,
        );
      } else {
        await _repository.saveRecord(
          ownerId: ownerId,
          vehicleId: vehicleId,
          recordId: recordId,
          isNew: existing == null,
          details: details,
          attachment: attachment,
        );
      }
      _removeOldFile(attachment);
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

  Future<MaintenanceAttachment> _uploadPicked() async {
    final uploaded = _uploaded;
    if (uploaded != null) return uploaded;
    final picked = _picked!;
    final fileStore = _fileStore;
    if (fileStore == null) {
      _uploadFailed = true;
      throw const DataException(DataFailure.fileStorageUnavailable);
    }
    final path = MaintenanceRules.newAttachmentPath(
      ownerId,
      vehicleId,
      recordId,
      picked.type,
    );
    try {
      await fileStore.upload(path, picked);
    } on DataException {
      _uploadFailed = true;
      rethrow;
    } catch (_) {
      _uploadFailed = true;
      throw const DataException(DataFailure.unknown);
    }
    return _uploaded = MaintenanceAttachment(
      path: path,
      type: picked.type,
      sizeBytes: picked.bytes.length,
      name: picked.name,
    );
  }

  /// After a replacement or removal the previous file is no longer
  /// referenced. Removing it is best effort: anything left is removed with
  /// the vehicle's folder.
  void _removeOldFile(MaintenanceAttachment? current) {
    final previous = existing?.attachment;
    final fileStore = _fileStore;
    if (previous == null || fileStore == null) return;
    if (previous.path == current?.path) return;
    unawaited(fileStore.delete(previous.path).catchError((Object _) {}));
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

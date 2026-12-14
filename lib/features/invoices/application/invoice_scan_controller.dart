import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/ai/ai_service.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/files/attachment.dart';
import '../../../shared/files/attachment_picker.dart';
import '../../../shared/files/file_store.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../domain/invoice.dart';
import '../domain/invoice_extraction.dart';
import '../domain/invoice_repository.dart';

/// The services of invoice scanning. `null` in `GarageServices` when this
/// build has no AI service; scanning is then not offered.
class InvoiceScanServices {
  const InvoiceScanServices({
    required this.invoices,
    required this.consent,
    required this.extractor,
  });

  final InvoiceRepository invoices;
  final AiConsentRepository consent;
  final InvoiceExtractor extractor;
}

/// Where the user takes the invoice from (INV-FR-01: photo or file).
enum InvoiceSource { camera, gallery, files }

/// The steps of SCR-12 (INV §6.1).
enum InvoiceScanStep {
  /// Choose the vehicle and take or pick the invoice.
  choose,

  /// Checking whether the user already agreed (first scan only).
  checkingConsent,

  /// INV-FR-07: the privacy notice, before the first invoice is sent.
  consent,

  /// INV-FR-08: the user did not agree; nothing was sent. Manual entry is
  /// offered.
  declined,

  /// Uploading the file and reading it (loading indicator, NFR-02).
  processing,

  /// INV-FR-03/04: the read values, editable, missing ones marked.
  review,

  /// INV-FR-06: the maintenance record was created.
  saved,
}

/// What is being done while [InvoiceScanStep.processing].
enum InvoiceProcessingStage { uploading, reading }

/// State and actions of an invoice scan (SCR-12, INV-FR-01 … 12).
///
/// Order of a scan: pick → consent (first time) → upload the file and
/// record a pending invoice → read it with the AI service → review → on
/// "Confirm and save" the maintenance record is created and the invoice
/// approved. Nothing is created before confirmation (INV-FR-05); leaving
/// the review marks the invoice rejected.
///
/// Every step that failed can be retried; finished steps are not repeated
/// (the file is uploaded once, the invoice id is kept), so a retry never
/// creates a second invoice or record (NFR-09).
class InvoiceScanController extends ChangeNotifier {
  InvoiceScanController({
    required this._services,
    required this._fileStore,
    required this._picker,
    required this.ownerId,
    required this._vehicleId,
  });

  final InvoiceScanServices _services;

  /// `null` when file storage is not configured in this build: invoices
  /// cannot be stored securely, so scanning is unavailable (INV-FR-12).
  final FileStore? _fileStore;
  final AttachmentPicker _picker;
  final String ownerId;

  String _vehicleId;
  InvoiceScanStep _step = InvoiceScanStep.choose;
  InvoiceProcessingStage _stage = InvoiceProcessingStage.uploading;
  PickedAttachment? _file;
  String? _invoiceId;
  InvoiceFile? _storedFile;
  bool _pendingSaved = false;
  bool _consentKnown = false;
  InvoiceExtraction? _extraction;

  bool _isPicking = false;
  bool _isSavingConsent = false;
  bool _isSaving = false;
  DataFailure? _pickFailure;
  DataFailure? _dataFailure;
  AiFailure? _aiFailure;
  DataFailure? _saveFailure;
  bool _isDisposed = false;

  /// Whether scanning is possible in this build.
  bool get isAvailable => _fileStore != null;
  bool get supportsCamera => _picker.supportsCamera;

  String get vehicleId => _vehicleId;
  InvoiceScanStep get step => _step;
  InvoiceProcessingStage get stage => _stage;

  /// The picked invoice, shown on the review screen.
  PickedAttachment? get file => _file;

  /// The values read from the invoice (on [InvoiceScanStep.review]).
  InvoiceExtraction? get extraction => _extraction;

  /// The invoice (and maintenance record) id once the file was stored.
  String? get invoiceId => _invoiceId;

  bool get isPicking => _isPicking;
  bool get isSavingConsent => _isSavingConsent;
  bool get isSaving => _isSaving;

  /// The last pick failed: permission denied, unsupported or too large
  /// (INV-FR-02, INV-FR-09).
  DataFailure? get pickFailure => _pickFailure;

  /// Checking consent, saving consent, uploading or recording the invoice
  /// failed. Retry with [retry].
  DataFailure? get dataFailure => _dataFailure;

  /// Reading the invoice failed (INV-FR-10). Retry with [retry], or enter
  /// the record by hand.
  AiFailure? get aiFailure => _aiFailure;

  /// "Confirm and save" failed; the values stay for retry.
  DataFailure? get saveFailure => _saveFailure;

  /// Changes the vehicle the invoice belongs to (before it is sent).
  void selectVehicle(String vehicleId) {
    if (_step != InvoiceScanStep.choose || _vehicleId == vehicleId) return;
    _vehicleId = vehicleId;
    _notify();
  }

  /// Takes a photo or picks a file, then continues with consent and
  /// reading. Cancelling the picker changes nothing.
  Future<void> pick(InvoiceSource source) async {
    if (_isPicking || _step != InvoiceScanStep.choose || !isAvailable) return;
    _isPicking = true;
    _pickFailure = null;
    _notify();
    PickedAttachment? picked;
    try {
      picked = switch (source) {
        InvoiceSource.camera => await _picker.pickImage(
          ImageSourceOption.camera,
        ),
        InvoiceSource.gallery => await _picker.pickImage(
          ImageSourceOption.gallery,
        ),
        InvoiceSource.files => await _picker.pickFile(),
      };
    } on DataException catch (e) {
      _pickFailure = e.failure;
    } catch (_) {
      _pickFailure = DataFailure.unknown;
    } finally {
      _isPicking = false;
      _notify();
    }
    if (picked == null) return;
    _file = picked;
    await _checkConsent();
  }

  Future<void> _checkConsent() async {
    if (_consentKnown) return _process();
    _step = InvoiceScanStep.checkingConsent;
    _dataFailure = null;
    _notify();
    try {
      _consentKnown = await _services.consent.hasInvoiceConsent(ownerId);
    } on DataException catch (e) {
      _dataFailure = e.failure;
      _notify();
      return;
    } catch (_) {
      _dataFailure = DataFailure.unknown;
      _notify();
      return;
    }
    if (_consentKnown) return _process();
    _step = InvoiceScanStep.consent;
    _notify();
  }

  /// INV-FR-08: stores the answer (yes/no and date). With consent the
  /// invoice is sent; without it nothing is sent and manual entry is
  /// offered. The notice is shown again only while the user has not agreed.
  Future<void> answerConsent({required bool granted}) async {
    if (_step != InvoiceScanStep.consent || _isSavingConsent) return;
    _isSavingConsent = true;
    _dataFailure = null;
    _notify();
    try {
      await _services.consent.saveInvoiceConsent(ownerId, granted: granted);
    } on DataException catch (e) {
      _dataFailure = e.failure;
    } catch (_) {
      _dataFailure = DataFailure.unknown;
    } finally {
      _isSavingConsent = false;
      _notify();
    }
    if (_dataFailure != null) return;
    if (!granted) {
      _file = null;
      _step = InvoiceScanStep.declined;
      _notify();
      return;
    }
    _consentKnown = true;
    await _process();
  }

  /// Uploads the file and records the pending invoice (each once), then
  /// reads it.
  Future<void> _process() async {
    final file = _file;
    if (file == null) return;
    _step = InvoiceScanStep.processing;
    _dataFailure = null;
    _aiFailure = null;
    _notify();
    try {
      _stage = InvoiceProcessingStage.uploading;
      _notify();
      final invoiceId = _invoiceId ??= _services.invoices.newInvoiceId(
        ownerId,
        _vehicleId,
      );
      final stored = _storedFile ??= await _upload(invoiceId, file);
      if (!_pendingSaved) {
        await _services.invoices.createPending(
          ownerId: ownerId,
          vehicleId: _vehicleId,
          invoiceId: invoiceId,
          file: stored,
        );
        _pendingSaved = true;
      }
      // The user left while the file was being stored: the invoice is not
      // sent to the AI service, and is marked rejected.
      if (_isDisposed) {
        discard();
        return;
      }
      _stage = InvoiceProcessingStage.reading;
      _notify();
      _extraction = await _services.extractor.extract(file);
      _step = InvoiceScanStep.review;
    } on DataException catch (e) {
      _dataFailure = e.failure;
    } on AiException catch (e) {
      _aiFailure = e.failure;
    } catch (_) {
      _aiFailure = AiFailure.unknown;
    } finally {
      _notify();
    }
  }

  Future<InvoiceFile> _upload(String invoiceId, PickedAttachment file) async {
    final fileStore = _fileStore;
    if (fileStore == null) {
      throw const DataException(DataFailure.fileStorageUnavailable);
    }
    final path = InvoiceStoragePaths.newFilePath(
      ownerId,
      _vehicleId,
      invoiceId,
      file.type,
    );
    await fileStore.upload(path, file);
    return InvoiceFile(
      path: path,
      type: file.type,
      sizeBytes: file.bytes.length,
      name: file.name,
    );
  }

  /// Repeats the step that failed (consent check or save, upload, reading).
  Future<void> retry() async {
    switch (_step) {
      case InvoiceScanStep.checkingConsent:
        await _checkConsent();
      case InvoiceScanStep.processing:
        await _process();
      case InvoiceScanStep.consent:
      case InvoiceScanStep.choose:
      case InvoiceScanStep.declined:
      case InvoiceScanStep.review:
      case InvoiceScanStep.saved:
        break;
    }
  }

  /// Back to the start after the user declined, to scan another invoice.
  void restart() {
    if (_step != InvoiceScanStep.declined) return;
    _file = null;
    _pickFailure = null;
    _dataFailure = null;
    _step = InvoiceScanStep.choose;
    _notify();
  }

  /// "Confirm and save" (INV-FR-05/06). Returns `true` only after the
  /// server confirmed the record.
  Future<bool> confirm(MaintenanceDetails details) async {
    final invoiceId = _invoiceId;
    if (_step != InvoiceScanStep.review || _isSaving || invoiceId == null) {
      return false;
    }
    _isSaving = true;
    _saveFailure = null;
    _notify();
    try {
      await _services.invoices.approve(
        ownerId: ownerId,
        vehicleId: _vehicleId,
        invoiceId: invoiceId,
        details: details,
      );
      _step = InvoiceScanStep.saved;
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

  /// The user left without confirming: no record is created, and a stored
  /// invoice is marked rejected (best effort; it stays pending otherwise).
  void discard() {
    final invoiceId = _invoiceId;
    if (invoiceId == null || !_pendingSaved || _step == InvoiceScanStep.saved) {
      return;
    }
    _pendingSaved = false;
    unawaited(
      _services.invoices
          .reject(ownerId: ownerId, vehicleId: _vehicleId, invoiceId: invoiceId)
          .catchError((Object _) {}),
    );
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

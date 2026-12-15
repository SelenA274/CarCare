import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/firestore_error_mapper.dart';
import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/files/attachment.dart';
import '../../maintenance/data/firestore_maintenance_repository.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../domain/invoice.dart';
import '../domain/invoice_repository.dart';

/// Firestore field names of an invoice (Invoice entity, master PRD §11).
abstract final class InvoiceFields {
  static const status = 'status';
  static const filePath = 'filePath';
  static const fileType = 'fileType';
  static const fileSize = 'fileSize';
  static const fileName = 'fileName';

  /// The maintenance record created from this invoice; set on approval.
  static const maintenanceRecordId = 'maintenanceRecordId';
}

/// Maps stored invoices.
abstract final class InvoiceMapper {
  /// The file of the invoice stored as [data], only when the invoice is
  /// approved, linked to the maintenance record [recordId], and its file
  /// is in the invoice's own folder; otherwise `null`.
  static InvoiceFile? linkedFileOf(
    Map<String, dynamic>? data, {
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required String recordId,
  }) {
    if (data == null ||
        data[InvoiceFields.status] != InvoiceReviewStatus.approved.name ||
        data[InvoiceFields.maintenanceRecordId] != recordId ||
        data[VehicleRecordStore.ownerIdField] != ownerId ||
        data[VehicleRecordStore.vehicleIdField] != vehicleId) {
      return null;
    }
    final type = AttachmentType.fromExtension(data[InvoiceFields.fileType]);
    final path = data[InvoiceFields.filePath];
    final size = data[InvoiceFields.fileSize];
    final name = data[InvoiceFields.fileName];
    if (type == null ||
        path is! String ||
        size is! int ||
        size <= 0 ||
        (name != null && name is! String) ||
        !InvoiceStoragePaths.isFileOf(
          path,
          ownerId: ownerId,
          vehicleId: vehicleId,
          invoiceId: invoiceId,
          type: type,
        )) {
      return null;
    }
    return InvoiceFile(
      path: path,
      type: type,
      sizeBytes: size,
      name: name as String?,
    );
  }
}

/// [InvoiceRepository] backed by Cloud Firestore. The rules in
/// `firestore.rules` check every write, including that an approved invoice
/// and its maintenance record are written together and point to each other.
class FirestoreInvoiceRepository implements InvoiceRepository {
  FirestoreInvoiceRepository({FirebaseFirestore? firestore})
    : _store = VehicleRecordStore(firestore: firestore, collection: collection);

  static const String collection = 'invoices';

  final VehicleRecordStore _store;

  @override
  String newInvoiceId(String ownerId, String vehicleId) =>
      _store.newId(ownerId, vehicleId);

  @override
  Future<void> createPending({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required InvoiceFile file,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: invoiceId,
    isNew: true,
    fields: {
      InvoiceFields.status: InvoiceReviewStatus.pending.name,
      InvoiceFields.filePath: file.path,
      InvoiceFields.fileType: file.type.extension,
      InvoiceFields.fileSize: file.sizeBytes,
      InvoiceFields.fileName: MaintenanceMapper.shortFileName(file.name),
      InvoiceFields.maintenanceRecordId: null,
    },
  );

  @override
  Future<void> approve({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required MaintenanceDetails details,
  }) => _store.runVehicleTransaction(
    ownerId: ownerId,
    vehicleId: vehicleId,
    operation: 'approve',
    action: (tx, collectionOf, _) async {
      final invoiceRef = collectionOf(collection).doc(invoiceId);
      final invoice = await tx.get(invoiceRef);
      if (!invoice.exists) return DataFailure.notFound;
      final data = invoice.data()!;
      final status = data[InvoiceFields.status];
      // A retry after a save the server already confirmed.
      if (status == InvoiceReviewStatus.approved.name &&
          data[InvoiceFields.maintenanceRecordId] == invoiceId) {
        return null;
      }
      if (status != InvoiceReviewStatus.pending.name) {
        return DataFailure.notAllowedInCurrentState;
      }
      final recordRef = collectionOf(FirestoreMaintenanceRepository.collection)
          .doc(invoiceId);
      tx.set(recordRef, {
        ...MaintenanceMapper.toMap(details, null),
        MaintenanceFields.source: MaintenanceSource.invoice.name,
        MaintenanceFields.invoiceId: invoiceId,
        VehicleRecordStore.ownerIdField: ownerId,
        VehicleRecordStore.vehicleIdField: vehicleId,
        VehicleRecordStore.createdAtField: FieldValue.serverTimestamp(),
        VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
      });
      tx.update(invoiceRef, {
        InvoiceFields.status: InvoiceReviewStatus.approved.name,
        InvoiceFields.maintenanceRecordId: invoiceId,
        VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
      });
      return null;
    },
  );

  @override
  Future<InvoiceFile> linkedFile({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required String recordId,
  }) async {
    final data = await _store.fetch(
      ownerId: ownerId,
      vehicleId: vehicleId,
      recordId: invoiceId,
    );
    final file = InvoiceMapper.linkedFileOf(
      data,
      ownerId: ownerId,
      vehicleId: vehicleId,
      invoiceId: invoiceId,
      recordId: recordId,
    );
    if (file == null) throw const DataException(DataFailure.notFound);
    return file;
  }

  @override
  Future<void> reject({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: invoiceId,
    isNew: false,
    fields: {InvoiceFields.status: InvoiceReviewStatus.rejected.name},
  );
}

/// [AiConsentRepository] storing the answer in the user's account document
/// `users/{uid}` (User entity, master PRD §11): yes/no and the server date.
class FirestoreAiConsentRepository implements AiConsentRepository {
  FirestoreAiConsentRepository({this._firestore});

  static const String consentField = 'invoiceAiConsent';
  static const String consentAtField = 'invoiceAiConsentAt';

  final FirebaseFirestore? _firestore;

  DocumentReference<Map<String, dynamic>> _user(String ownerId) =>
      (_firestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(ownerId);

  @override
  Future<bool> hasInvoiceConsent(String ownerId) => _run('read', () async {
    final doc = await _user(ownerId)
        .get(const GetOptions(source: Source.server));
    return doc.data()?[consentField] == true;
  });

  @override
  Future<void> saveInvoiceConsent(String ownerId, {required bool granted}) =>
      _run(
        'save',
        () => _user(ownerId).set({
          consentField: granted,
          consentAtField: FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
      );

  static Future<T> _run<T>(
    String operation,
    Future<T> Function() action,
  ) async {
    try {
      return await action().timeout(serverConfirmationTimeout);
    } on FirebaseException catch (e) {
      _log(operation, e.code);
      throw DataException(mapFirestoreErrorCode(e.code));
    } on TimeoutException {
      _log(operation, 'timeout');
      throw const DataException(DataFailure.network);
    } catch (e) {
      _log(operation, e.runtimeType.toString());
      throw const DataException(DataFailure.unknown);
    }
  }

  static void _log(String operation, String code) {
    if (kDebugMode) debugPrint('[CarCare][consent] $operation failed: $code');
  }
}

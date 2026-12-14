import '../../../shared/data/data_failure.dart';
import '../../../shared/files/attachment.dart';
import '../../maintenance/domain/maintenance_record.dart';
import 'invoice.dart';
import 'invoice_extraction.dart';

/// Stores scanned invoices of the signed-in user's vehicles
/// (`users/{uid}/vehicles/{vehicleId}/invoices/{invoiceId}`).
///
/// Every write completes only after the server confirmed it and fails with
/// a `DataException` otherwise. Invoices are added only to active vehicles.
abstract interface class InvoiceRepository {
  /// A new invoice id, kept by the scan for every retry (NFR-09).
  String newInvoiceId(String ownerId, String vehicleId);

  /// Records the uploaded [file] as a pending invoice (INV-FR-06). Saving
  /// the same id again updates it (a retry never duplicates it).
  Future<void> createPending({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required InvoiceFile file,
  });

  /// The user confirmed the reviewed values (INV-FR-05, INV-FR-06): in one
  /// write, creates the maintenance record (source "invoice", linked to the
  /// invoice) and marks the invoice approved. The record's id is the
  /// invoice's id, so an invoice is linked to at most one record (master
  /// PRD §11); a retry after a confirmed save succeeds without a change.
  Future<void> approve({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required MaintenanceDetails details,
  });

  /// The file of the approved invoice [invoiceId] that created the
  /// maintenance record [recordId], to show the original invoice from the
  /// record (MNT US03 AC4). Fails with [DataFailure.notFound] when the
  /// invoice no longer exists, is not approved, is not linked to this
  /// record, or its stored file is not in the invoice's own folder.
  Future<InvoiceFile> linkedFile({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required String recordId,
  });

  /// The user left the review without confirming: the invoice is kept as
  /// rejected and no maintenance record is created (INV-FR-05).
  Future<void> reject({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
  });
}

/// The user's consent to send invoices to the external AI service
/// (INV-FR-07, INV-FR-08), stored in the account (yes/no and date).
abstract interface class AiConsentRepository {
  /// Whether the user has agreed. Read from the server.
  Future<bool> hasInvoiceConsent(String ownerId);

  /// Stores the user's answer with the server's date.
  Future<void> saveInvoiceConsent(String ownerId, {required bool granted});
}

/// Reads the four fields from an invoice file with the AI service
/// (INV-FR-01). Only the file is sent: no account, vehicle or plate data
/// (INV-FR-12). Throws an `AiException` on failure.
abstract interface class InvoiceExtractor {
  Future<InvoiceExtraction> extract(PickedAttachment file);
}

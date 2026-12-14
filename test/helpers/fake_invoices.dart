import 'dart:async';

import 'package:car_care/features/invoices/application/invoice_scan_controller.dart';
import 'package:car_care/features/invoices/data/ai_invoice_extractor.dart';
import 'package:car_care/features/invoices/domain/invoice.dart';
import 'package:car_care/features/invoices/domain/invoice_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/data/data_failure.dart';

import 'fake_record_repositories.dart';

/// [AiService] returning a prepared answer, recording every request.
class FakeAiService implements AiService {
  FakeAiService({this.response = '{}'});

  /// The text of the next answers.
  String response;

  /// Thrown instead, when set.
  AiFailure? failure;

  /// When set, every request waits for it (loading state).
  Completer<void>? gate;

  final List<AiRequest> requests = [];

  @override
  Future<AiResponse> generate(AiRequest request) async {
    requests.add(request);
    await gate?.future;
    if (failure != null) throw AiException(failure!);
    return AiResponse(response);
  }
}

/// A stored invoice in [FakeInvoiceRepository].
class FakeInvoice {
  FakeInvoice({
    required this.ownerId,
    required this.vehicleId,
    required this.file,
  });
  final String ownerId;
  final String vehicleId;
  final InvoiceFile file;
  InvoiceReviewStatus status = InvoiceReviewStatus.pending;
  String? maintenanceRecordId;
}

/// In-memory [InvoiceRepository]. Approving creates the maintenance record
/// in [maintenance] (source invoice, same id), like the Firestore
/// transaction.
class FakeInvoiceRepository implements InvoiceRepository {
  FakeInvoiceRepository({required this.maintenance});

  final FakeMaintenanceRepository maintenance;
  final Map<String, FakeInvoice> invoices = {};
  int _nextId = 1;

  DataFailure? createFailure;
  DataFailure? approveFailure;
  int createCalls = 0;
  int approveCalls = 0;
  int rejectCalls = 0;

  @override
  String newInvoiceId(String ownerId, String vehicleId) =>
      'invoice${_nextId++}';

  @override
  Future<void> createPending({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required InvoiceFile file,
  }) async {
    createCalls++;
    if (createFailure != null) throw DataException(createFailure!);
    invoices[invoiceId] = FakeInvoice(
      ownerId: ownerId,
      vehicleId: vehicleId,
      file: file,
    );
  }

  @override
  Future<void> approve({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required MaintenanceDetails details,
  }) async {
    approveCalls++;
    if (approveFailure != null) throw DataException(approveFailure!);
    final invoice = invoices[invoiceId];
    if (invoice == null) throw const DataException(DataFailure.notFound);
    if (invoice.status == InvoiceReviewStatus.approved) return;
    if (invoice.status != InvoiceReviewStatus.pending) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    invoice
      ..status = InvoiceReviewStatus.approved
      ..maintenanceRecordId = invoiceId;
    maintenance.seed(
      ownerId,
      MaintenanceRecord(
        id: invoiceId,
        vehicleId: vehicleId,
        details: details,
        source: MaintenanceSource.invoice,
        invoiceId: invoiceId,
        createdAt: DateTime.now(),
      ),
    );
  }

  /// Thrown by [linkedFile] when set.
  DataFailure? linkedFileFailure;
  int linkedFileCalls = 0;

  /// When set, [linkedFile] waits for it (loading state).
  Completer<void>? linkedFileGate;

  /// Adds an approved invoice linked to the record with the same id.
  void seedApproved({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required InvoiceFile file,
  }) {
    invoices[invoiceId] =
        FakeInvoice(ownerId: ownerId, vehicleId: vehicleId, file: file)
          ..status = InvoiceReviewStatus.approved
          ..maintenanceRecordId = invoiceId;
  }

  @override
  Future<InvoiceFile> linkedFile({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
    required String recordId,
  }) async {
    linkedFileCalls++;
    await linkedFileGate?.future;
    if (linkedFileFailure != null) throw DataException(linkedFileFailure!);
    final invoice = invoices[invoiceId];
    if (invoice == null ||
        invoice.ownerId != ownerId ||
        invoice.vehicleId != vehicleId ||
        invoice.status != InvoiceReviewStatus.approved ||
        invoice.maintenanceRecordId != recordId) {
      throw const DataException(DataFailure.notFound);
    }
    return invoice.file;
  }

  @override
  Future<void> reject({
    required String ownerId,
    required String vehicleId,
    required String invoiceId,
  }) async {
    rejectCalls++;
    final invoice = invoices[invoiceId];
    if (invoice == null || invoice.status != InvoiceReviewStatus.pending) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    invoice.status = InvoiceReviewStatus.rejected;
  }
}

/// In-memory [AiConsentRepository].
class FakeAiConsentRepository implements AiConsentRepository {
  FakeAiConsentRepository({this.granted});

  /// The stored answer; `null` = never asked.
  bool? granted;
  DataFailure? readFailure;
  DataFailure? saveFailure;
  int readCalls = 0;
  final List<bool> saved = [];

  @override
  Future<bool> hasInvoiceConsent(String ownerId) async {
    readCalls++;
    if (readFailure != null) throw DataException(readFailure!);
    return granted ?? false;
  }

  @override
  Future<void> saveInvoiceConsent(
    String ownerId, {
    required bool granted,
  }) async {
    if (saveFailure != null) throw DataException(saveFailure!);
    saved.add(granted);
    this.granted = granted;
  }
}

/// The scan services with in-memory fakes and the real extractor on top of
/// [ai].
class FakeInvoiceScanning {
  FakeInvoiceScanning({
    required FakeMaintenanceRepository maintenance,
    FakeAiService? ai,
    bool? consent,
  }) : ai = ai ?? FakeAiService(),
       consent = FakeAiConsentRepository(granted: consent),
       invoices = FakeInvoiceRepository(maintenance: maintenance);

  final FakeAiService ai;
  final FakeAiConsentRepository consent;
  final FakeInvoiceRepository invoices;

  InvoiceScanServices get services => InvoiceScanServices(
    invoices: invoices,
    consent: consent,
    extractor: AiInvoiceExtractor(ai),
  );
}

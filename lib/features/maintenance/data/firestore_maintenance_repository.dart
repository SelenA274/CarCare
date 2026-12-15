import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/files/attachment.dart';
import '../../../shared/files/file_store.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_repository.dart';

/// Firestore field names of a maintenance record.
abstract final class MaintenanceFields {
  static const type = 'type';
  static const date = 'date';
  static const odometerKm = 'odometerKm';
  static const description = 'description';
  static const costAgorot = 'costAgorot';
  static const source = 'source';
  static const invoiceId = 'invoiceId';
  static const attachmentPath = 'attachmentPath';
  static const attachmentType = 'attachmentType';
  static const attachmentSize = 'attachmentSize';
  static const attachmentName = 'attachmentName';
}

/// Converts records to and from Firestore maps. Pure, unit-tested.
abstract final class MaintenanceMapper {
  static Map<String, Object?> toMap(
    MaintenanceDetails details,
    MaintenanceAttachment? attachment,
  ) => {
    MaintenanceFields.type: details.type.name,
    MaintenanceFields.date: CalendarDate.format(details.date),
    MaintenanceFields.odometerKm: details.odometerKm,
    MaintenanceFields.description: details.description,
    MaintenanceFields.costAgorot: details.costAgorot,
    MaintenanceFields.attachmentPath: attachment?.path,
    MaintenanceFields.attachmentType: attachment?.type.extension,
    MaintenanceFields.attachmentSize: attachment?.sizeBytes,
    MaintenanceFields.attachmentName: shortFileName(attachment?.name),
  };

  /// The longest original file name kept (shown only as a label).
  static const int attachmentNameMaxLength = 120;

  static String? shortFileName(String? name) {
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length <= attachmentNameMaxLength) return trimmed;
    // Keep the extension visible.
    final dot = trimmed.lastIndexOf('.');
    final ext = dot > 0 && trimmed.length - dot <= 5
        ? trimmed.substring(dot)
        : '';
    return '${trimmed.substring(0, attachmentNameMaxLength - ext.length - 1)}\u2026$ext';
  }

  /// `null` when the document is not a valid record.
  static MaintenanceRecord? fromMap(String id, Map<String, dynamic> data) {
    final type = _byName(
      MaintenanceEventType.values,
      data[MaintenanceFields.type],
    );
    final date = CalendarDate.parse(data[MaintenanceFields.date]);
    if (type == null || date == null) return null;
    final vehicleId = data[VehicleRecordStore.vehicleIdField];
    final path = data[MaintenanceFields.attachmentPath];
    final attachmentType = AttachmentType.fromExtension(
      data[MaintenanceFields.attachmentType],
    );
    return MaintenanceRecord(
      id: id,
      vehicleId: vehicleId is String ? vehicleId : '',
      details: MaintenanceDetails(
        type: type,
        date: date,
        odometerKm: _int(data[MaintenanceFields.odometerKm]),
        description: data[MaintenanceFields.description] as String?,
        costAgorot: _int(data[MaintenanceFields.costAgorot]),
      ),
      source:
          _byName(MaintenanceSource.values, data[MaintenanceFields.source]) ??
          MaintenanceSource.manual,
      invoiceId: data[MaintenanceFields.invoiceId] as String?,
      attachment: path is String && attachmentType != null
          ? MaintenanceAttachment(
              path: path,
              type: attachmentType,
              sizeBytes: _int(data[MaintenanceFields.attachmentSize]) ?? 0,
              name: data[MaintenanceFields.attachmentName] as String?,
            )
          : null,
      createdAt: (data[VehicleRecordStore.createdAtField] as Timestamp?)
          ?.toDate(),
    );
  }

  static int? _int(Object? value) => value is num ? value.toInt() : null;

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

/// [MaintenanceRepository] backed by Cloud Firestore; files through
/// [FileStore].
class FirestoreMaintenanceRepository implements MaintenanceRepository {
  FirestoreMaintenanceRepository({
    FirebaseFirestore? firestore,
    required this._fileStore,
  }) : _store = VehicleRecordStore(
         firestore: firestore,
         collection: collection,
       );

  static const String collection = 'maintenance';

  final VehicleRecordStore _store;

  /// `null` when file storage is not configured in this build.
  final FileStore? _fileStore;

  @override
  Stream<List<MaintenanceRecord>> watchRecords(
    String ownerId,
    String vehicleId,
  ) => _store.watch(ownerId, vehicleId, MaintenanceMapper.fromMap);

  @override
  String newRecordId(String ownerId, String vehicleId) =>
      _store.newId(ownerId, vehicleId);

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required MaintenanceDetails details,
    required MaintenanceAttachment? attachment,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: recordId,
    isNew: isNew,
    fields: {
      ...MaintenanceMapper.toMap(details, attachment),
      // Records created in the form are manual (MNT-FR-08). An edit keeps
      // the source and invoice link the record already has.
      if (isNew) MaintenanceFields.source: MaintenanceSource.manual.name,
    },
    // Only a periodic service has a next-service reminder (FR-036); one
    // that is changed to another type loses it in the same write.
    alsoDelete: [
      if (details.type != MaintenanceEventType.periodicService)
        FirestoreNextServiceReminderRepository.reminderOf(recordId),
    ],
  );

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) async {
    // The record's next-service reminder goes with it, so no reminder is
    // left pointing to a missing record.
    final data = await _store.delete(
      ownerId: ownerId,
      vehicleId: vehicleId,
      recordId: recordId,
      alsoDelete: [FirestoreNextServiceReminderRepository.reminderOf(recordId)],
    );
    // The record is gone; its file is no longer referenced. Removing it is
    // best effort: anything left is removed with the vehicle's folder.
    final path = data?[MaintenanceFields.attachmentPath];
    final fileStore = _fileStore;
    if (path is String && fileStore != null) {
      unawaited(fileStore.delete(path).catchError((Object _) {}));
    }
  }
}

/// [NextServiceReminderRepository] writing to the vehicle's `reminders`
/// collection, in the shape of the Reminder entity (REM §9.1).
class FirestoreNextServiceReminderRepository
    implements NextServiceReminderRepository {
  FirestoreNextServiceReminderRepository({FirebaseFirestore? firestore})
    : _store = VehicleRecordStore(firestore: firestore, collection: collection);

  static const String collection = 'reminders';

  final VehicleRecordStore _store;

  /// One reminder per maintenance record, so a retry never duplicates it.
  static String reminderIdFor(String recordId) => 'nextService_$recordId';

  /// The reminder document of the maintenance record [recordId].
  static VehicleDocument reminderOf(String recordId) =>
      (collection: collection, id: reminderIdFor(recordId));

  @override
  Future<void> saveNextServiceReminder({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required DateTime dueDate,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: reminderIdFor(recordId),
    isNew: true,
    fields: {
      'type': 'nextService',
      'dueDate': CalendarDate.format(dueDate),
      'status': 'active',
      'sourceType': 'maintenance',
      'sourceId': recordId,
    },
  );
}

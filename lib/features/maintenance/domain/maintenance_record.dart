import 'package:flutter/foundation.dart';

import '../../../shared/files/attachment.dart';

/// Event types of a maintenance record (MNT-FR-01).
enum MaintenanceEventType {
  periodicService,
  repair,
  inspection,
  partReplacement,
  custom,
}

/// Where a record came from (MNT-FR-08). Records entered in the form are
/// [manual]; records created by confirming a scanned invoice (invoice
/// scanning feature, FR-029/FR-030) are [invoice] and keep the invoice id.
enum MaintenanceSource { manual, invoice }

/// The single file attached to a record (MNT-FR-04): JPG, PNG or PDF up to
/// 10 MB, stored privately under the vehicle's folder.
@immutable
class MaintenanceAttachment {
  const MaintenanceAttachment({
    required this.path,
    required this.type,
    required this.sizeBytes,
    this.name,
  });

  /// Storage path; never a URL.
  final String path;
  final AttachmentType type;
  final int sizeBytes;

  /// Original file name for documents, `null` for photos.
  final String? name;

  @override
  bool operator ==(Object other) =>
      other is MaintenanceAttachment &&
      other.path == path &&
      other.type == type &&
      other.sizeBytes == sizeBytes &&
      other.name == name;

  @override
  int get hashCode => Object.hash(path, type, sizeBytes, name);
}

/// The user-editable fields of a record (MNT-FR-01, MNT-FR-04).
@immutable
class MaintenanceDetails {
  const MaintenanceDetails({
    required this.type,
    required this.date,
    this.odometerKm,
    this.description,
    this.costAgorot,
  });

  final MaintenanceEventType type;

  /// Calendar date of the event (local midnight).
  final DateTime date;
  final int? odometerKm;
  final String? description;

  /// Cost in agorot (₪ × 100), so totals are exact.
  final int? costAgorot;

  @override
  bool operator ==(Object other) =>
      other is MaintenanceDetails &&
      other.type == type &&
      other.date == date &&
      other.odometerKm == odometerKm &&
      other.description == description &&
      other.costAgorot == costAgorot;

  @override
  int get hashCode =>
      Object.hash(type, date, odometerKm, description, costAgorot);
}

/// A maintenance or repair record of one vehicle (MaintenanceRecord, master
/// PRD §11).
@immutable
class MaintenanceRecord {
  const MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.details,
    this.source = MaintenanceSource.manual,
    this.invoiceId,
    this.attachment,
    this.createdAt,
  });

  final String id;
  final String vehicleId;
  final MaintenanceDetails details;
  final MaintenanceSource source;

  /// The confirmed invoice this record was created from (source invoice).
  final String? invoiceId;
  final MaintenanceAttachment? attachment;

  /// Server time of creation; `null` until the server set it.
  final DateTime? createdAt;

  MaintenanceEventType get type => details.type;
  DateTime get date => details.date;

  /// Newest first: by event date, then by creation time (MNT-FR-05).
  static int newestFirst(MaintenanceRecord a, MaintenanceRecord b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final aCreated = a.createdAt, bCreated = b.createdAt;
    if (aCreated == null && bCreated == null) return b.id.compareTo(a.id);
    // A record whose server time is still pending is the newest.
    if (aCreated == null) return -1;
    if (bCreated == null) return 1;
    return bCreated.compareTo(aCreated);
  }

  @override
  bool operator ==(Object other) =>
      other is MaintenanceRecord &&
      other.id == id &&
      other.vehicleId == vehicleId &&
      other.details == details &&
      other.source == source &&
      other.invoiceId == invoiceId &&
      other.attachment == attachment &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    vehicleId,
    details,
    source,
    invoiceId,
    attachment,
    createdAt,
  );
}

/// Count and total cost of a vehicle's records (records without a cost are
/// counted but add nothing to the total).
@immutable
class MaintenanceTotals {
  const MaintenanceTotals({required this.count, required this.costAgorot});

  factory MaintenanceTotals.of(Iterable<MaintenanceRecord> records) {
    var count = 0;
    var total = 0;
    for (final r in records) {
      count++;
      total += r.details.costAgorot ?? 0;
    }
    return MaintenanceTotals(count: count, costAgorot: total);
  }

  final int count;
  final int costAgorot;
}

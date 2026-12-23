# Maintenance Log (MNT)

| | |
|---|---|
| Feature ID | `MNT` |
| Status | ✅ Implemented |
| Feature PRD | `CarCare_PRD_MaintenanceLog_v1.0.docx` (13/12/2026), based on main PRD V1.1 |
| Main PRD V1.2 | FR-011 – FR-013, US-03, SCR-06 |
| Responsible | Selen Amasha |
| Code | `lib/features/maintenance/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)) |

Status legend: [README.md](../README.md#status-legend). Records under a vehicle
share one design (storage, saving rules, dashboard section):
[architecture.md §7](../architecture/architecture.md#7-records-under-a-vehicle).

## 1. Scope

**Included (PRD §3.1):** a maintenance record with a type and a required date;
optional odometer, description, cost and one attached file (JPG, PNG or PDF up
to 10 MB); history by date, newest first, with details, edit and delete; a
source label (manual or from invoice); after a periodic service, the
next-service reminder suggestion.

**Not included (PRD §3.2):** AI extraction from an invoice and its confirmation
belong to [INV](INV-invoice-scanning.md); MNT shows the "From invoice" label and
the link to the invoice. More than one file per record (OQ-12).

**Depends on:** [GAR](GAR-my-garage.md). Used by [REM](REM-service-reminders.md)
(FR-023, FR-036), [EXP](EXP-expenses.md) (FR-016), [AI](AI-ai-assistant.md)
(FR-031) and [INV](INV-invoice-scanning.md) (FR-030).

## 2. Screens

| Screen | File (`lib/features/maintenance/presentation/` unless noted) |
|---|---|
| History (SCR-06), newest first, with count and total cost | `maintenance_history_screen.dart` |
| Add / edit | `maintenance_form_screen.dart` |
| Details, attachment, original invoice | `maintenance_details_screen.dart`; the original invoice: `lib/features/invoices/presentation/linked_invoice_view.dart` ([INV §2](INV-invoice-scanning.md#2-screens)) |
| Next-service suggestion (FR-036) | `maintenance_flows.dart` |
| "Add maintenance" in the Add list | `lib/app/shell/add_record_sheet.dart` |

## 3. Implementation

- The attachment is uploaded before the record is saved, to
  `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}/{random}.{ext}`
  through the `carcare-files` Edge Function
  ([architecture.md §8](../architecture/architecture.md#8-files)). The record
  points at the file only after the upload succeeded.
- After a periodic service the app suggests a next-service reminder, 6 months
  later by default. The date can be changed and the suggestion declined. The
  reminder itself belongs to REM ([REM-service-reminders.md](REM-service-reminders.md)).
- Deleting a periodic service, or changing its type, deletes its next-service
  reminder in the same transaction.
- A record created from an invoice has no attachment of its own; it links to the
  invoice by id and shows the original invoice
  ([INV §4](INV-invoice-scanning.md#4-data-and-security-rules)).
- Maintenance costs are included in the monthly summary of EXP as "maintenance
  & repairs" without being copied.

## 4. Data and security rules

`users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}`:

| Field | Rule |
|---|---|
| Type | Required: periodic service, repair, inspection, part replacement, custom |
| Date | Required, not in the future |
| Odometer | Optional, 0 – 2,000,000 km |
| Description | Optional, up to 500 characters |
| Cost | Optional; 0 is allowed |
| Attachment | Optional, one file: JPG, PNG or PDF, up to 10 MB |
| Source | `manual` or `invoice`; never changes |
| Invoice id | Set only for a record created from an invoice |

`firestore.rules` (in addition to the shared record rules in
[architecture.md §5](../architecture/architecture.md#5-security-rules)):
- owner only, active vehicle, allowed fields only, value ranges that match the
  form, server times;
- attachment paths must be inside the record's own folder;
- a maintenance record cannot be in the future (the rules allow for UTC+14; the
  app checks the local date);
- a record with source `invoice` is accepted only in the write that approves its
  invoice ([INV §4](INV-invoice-scanning.md#4-data-and-security-rules)).

## 5. Tests

| File | Covers |
|---|---|
| `test/features/maintenance/maintenance_domain_test.dart` | Validation, order, next-service date, mapping |
| `test/features/record_validation_test.dart` | Dates and text limits, as in the rules (shared with FUEL and EXP) |
| `test/features/records_flows_test.dart` | The flows through the screens, including a failed upload and a retry (shared) |
| `test/features/records_responsive_test.dart` | Small and large phones, Hebrew and English, 2× text, accessibility (shared) |
| `test_emulator/firestore_rules_test.dart` | Security rules |
| `integration_test/records_flow_test.dart` | End to end on a device with the emulators (shared) |

Commands and current results: [README.md](../README.md#tests).

## 6. Setup and operations

No setup of its own. Attachments use the shared file service
([environments.md](../architecture/environments.md#supabase-file-storage-setup)).

## 7. Decisions

No team decisions are recorded for this feature. The next-service suggestion
follows FR-036 (6 months by default); the reminder rules are REM's.

## 8. Known limitations

- Uploading a maintenance attachment to the real Supabase project is not
  recorded as tested.
- A maintenance attachment that was uploaded and then discarded in the form
  stays in storage until the vehicle is deleted, and counts toward the quota.
  The unsaved-upload cleanup that vehicle photos have is not implemented for
  attachments.
- The load-time target (MNT-NFR-01) has not been measured.

## 9. Requirement status (PRD v1.0)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| MNT-FR-01 Record with type and date | ✅ | |
| MNT-FR-02 Missing fields marked | ✅ | |
| MNT-FR-03, 06 History by date, newest first | ✅ | |
| MNT-FR-04 Odometer, description, cost, one file | ✅ | |
| MNT-FR-05 File errors | ✅ | The record is not shown as having the file |
| MNT-FR-07 Details, edit, delete | ✅ | |
| MNT-FR-08 Source label and invoice link | ✅ | "Manual" / "From invoice" |
| MNT-FR-09 Owner only | ✅ | |
| MNT-FR-10 Network failure | ✅ | |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| MNT-AC-01 – MNT-AC-10 | ✅ | Implemented; covered by the tests in §5 |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| MNT-NFR-01 Performance, SCR-06 in 3 s | Not measured | |
| MNT-NFR-02 TLS, owner-only rules | ✅ | Rules tests |
| MNT-NFR-03 No account data or invoice content in logs and analytics | ✅ | The app has no analytics; debug logs carry the operation and an error code only (checked 23/12/2026) |
| MNT-NFR-04 Accessibility | 🟡 | Automated accessibility checks pass; no TalkBack walkthrough recorded |
| MNT-NFR-05 Server confirmation, no duplicates | ✅ | |
| MNT-NFR-06 Usability, one tap from the dashboard | ✅ | Two taps since 23/12/2026: Add → maintenance (D-13) |
| MNT-NFR-07 Error handling | ✅ | |
| MNT-NFR-08 Files | 🟡 | Implemented; upload to the real Supabase project not recorded |
| MNT-NFR-09 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

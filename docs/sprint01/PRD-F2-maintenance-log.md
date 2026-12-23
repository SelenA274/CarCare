# PRD – F2: Maintenance Log

> **Historical planning draft (13/12/2026), superseded.** Kept unchanged below.
> The official requirements are in `CarCare_PRD_MaintenanceLog_v1.0`; this draft
> uses the same ID prefix with **different meanings**. It differs from the
> official PRD, for example: other service types, a garage name, automatic odometer updates, no file attachments, and offline use.
> What was built: [../records-maintenance-fuel-expenses.md](../records-maintenance-fuel-expenses.md).

| | |
|---|---|
| Product | CarCare – Smart Vehicle Management |
| Feature ID | F2 (requirement prefix `MNT-`) |
| Responsible student | **Selen Amasha** |
| Version / date | 1.0 · 13/12/2026 |
| Status | **Planned – not implemented** |
| PRD v1.1 mapping | Maintenance history (README goal "Track maintenance history"); IDs to confirm (OQ-S3) |
| Depends on | F1 My Garage (vehicle entity, details screen, repository pattern) |
| Used by | F3 (optional "mark done → create record", Could) |

## 1. Feature overview

The Maintenance Log keeps a per-vehicle history of services and repairs: what was done, when, at what mileage, where, and how much it cost. The user adds, edits and deletes records from the vehicle details screen and sees the history newest first, with the total spent. Data is stored in the user's Firestore account.

## 2. Problem statement

Owners rarely remember when the oil, brakes or tyres were last changed or how much they spent. Garage invoices get lost, so when the car is sold there is no proof that it was maintained. When a problem comes back, the owner can't tell whether the same repair was already done recently. Keeping this history in paper folders or notes apps is inconsistent and can't be searched by vehicle.

## 3. Goals and non-goals

### Goals
- G1: Record a service in under 1 minute (2 required fields: type and date).
- G2: See a vehicle's full history, newest first, with the total cost.
- G3: Records stay private, persistent and tied to the right vehicle.

### Non-goals
- Invoice photos or scanning (Cloud Storage / AI: not available).
- Expense analytics, charts or exports (later "Expenses" feature).
- Garage directory or booking.
- Multi-currency (₪ only).

## 4. User type

Signed-in vehicle owner, for their own vehicles only (same as F1).

## 5. User stories

| ID | Story | Implements |
|---|---|---|
| MNT-US-01 | As a vehicle owner, I want to record a service with its type, date, mileage and cost, so that I keep a history of my car's care. | MNT-FR-01, 02 |
| MNT-US-02 | As a vehicle owner, I want to see a vehicle's maintenance history newest first, so that I know what was done last. | MNT-FR-03, 04 |
| MNT-US-03 | As a vehicle owner, I want to see how much I spent on maintenance for a vehicle, so that I understand its running cost. | MNT-FR-05 |
| MNT-US-04 | As a vehicle owner, I want to correct or delete a record, so that the history stays accurate. | MNT-FR-06, 07 |
| MNT-US-05 | As a vehicle owner, I want the vehicle's odometer to update when I log a service at a higher mileage, so that I don't have to enter it twice. | MNT-FR-08 |

## 6. Functional requirements

| ID | Requirement | Priority |
|---|---|---|
| MNT-FR-01 | The system allows adding a maintenance record to a vehicle with: service type and date (required); odometer (km), cost (₪), garage name, notes (optional). | Must |
| MNT-FR-02 | Service types: oil change, tyres, brakes, battery, annual test (טסט), periodic service, repair, other. "Other" requires a short custom title. | Must |
| MNT-FR-03 | The vehicle details screen shows the 3 most recent records and a "See all" action to the full history. | Must |
| MNT-FR-04 | The full history lists records newest first (date, then creation time), each showing type, date, odometer and cost. With no records it shows an empty state with "Add record". | Must |
| MNT-FR-05 | The history shows the total cost of all records of the vehicle, and the count of records. | Must |
| MNT-FR-06 | The system allows editing every field of a record with the same validation as adding. | Must |
| MNT-FR-07 | The system allows deleting a record after a confirmation. | Must |
| MNT-FR-08 | When a saved record's odometer is higher than the vehicle's odometer, the system updates the vehicle's odometer in the same write (batch). | Should |
| MNT-FR-09 | The history can be filtered by service type. | Could |
| MNT-FR-10 | Records are readable and writable only by the vehicle's owner (rules). | Must |

## 7. Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| MNT-NFR-01 | Security | Covered by the owner-only rule on `users/{uid}/**`; plus field validation (type in enum, cost ≥ 0). |
| MNT-NFR-02 | Performance | History of up to 200 records opens within 2 s; list uses lazy building. |
| MNT-NFR-03 | Offline | Same as F1: cached reads offline, queued writes, network failures show the friendly message, no crash. |
| MNT-NFR-04 | Reliability | No double submit; record + odometer update are one batch (all or nothing). Cost stored as integer agorot to avoid floating-point errors. |
| MNT-NFR-05 | Accessibility | As F1 (tap targets, labels, contrast, 2× text). Each list item announces type, date and cost. |
| MNT-NFR-06 | Localization | HE/EN strings; dates formatted per locale (`dd/MM/yyyy` in Hebrew); currency `₪1,234.50`; numbers LTR inside RTL text. |

## 8. User flow

```mermaid
flowchart TD
  A[Vehicle details] --> B[Recent records section]
  B -- Add record --> C[Record form]
  B -- See all --> D[Maintenance history + total]
  D -- Add --> C
  C -- Save valid --> D
  C -- Invalid --> C
  D -- Tap record --> E[Record form - edit]
  E -- Save --> D
  E -- Delete --> F{Confirm?}
  F -- Yes --> D
  F -- No --> E
```

## 9. UI requirements

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| SCR-05 Vehicle details (section) | Last 3 records | Add record, See all | Record form, History |
| SCR-06 Maintenance history | Full list + total | Add, open record, (filter – Could) | Record form |
| SCR-07 Record form (add/edit) | Enter a record | Save, Delete (edit only), back | History / details |

```
SCR-06 Maintenance history            SCR-07 Record form
┌───────────────────────────┐        ┌───────────────────────────┐
│ ←  Maintenance · Mazda 3  │        │ ←  Add record             │
├───────────────────────────┤        ├───────────────────────────┤
│ 7 records · Total ₪4,850  │        │ Service type * [Oil ch ▾] │
│ ┌───────────────────────┐ │        │ Date *        [12/11/2026]│
│ │ Oil change            │ │        │ Odometer (km) [84,200   ] │
│ │ 12/11/2026 · 84,200 km│ │        │ Cost (₪)      [450.00   ] │
│ │               ₪450.00 │ │        │ Garage        [________ ] │
│ └───────────────────────┘ │        │ Notes                     │
│ ┌───────────────────────┐ │        │ [______________________]  │
│ │ Annual test (טסט)     │ │        │ [______________________]  │
│ │ 03/06/2026 · 79,900 km│ │        │ [        Save         ]   │
│ │               ₪120.00 │ │        │ (edit) [Delete record]    │
│ └───────────────────────┘ │        └───────────────────────────┘
│              [+ Add]      │
└───────────────────────────┘
```

Date uses the Material date picker (locale-aware). Cost uses a decimal keyboard.

## 10. Data requirements

Path: `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}`.

| Field | Type | Required | Validation |
|---|---|---|---|
| `type` | string enum | yes | `oilChange`, `tyres`, `brakes`, `battery`, `annualTest`, `periodicService`, `repair`, `other` |
| `customTitle` | string | if `type == other` | trimmed, 1–40 chars |
| `date` | timestamp (date only, local midnight) | yes | not after today; not before vehicle `year − 1` |
| `odometerKm` | int | no | 0 … 2,000,000 |
| `costAgorot` | int | no | 0 … 100,000,000 (₪1,000,000) ; input max 2 decimals |
| `garage` | string | no | ≤ 60 chars |
| `notes` | string | no | ≤ 500 chars |
| `createdAt` / `updatedAt` | timestamp | yes | server timestamps |

Entity `MaintenanceRecord`; enum `ServiceType` (shared with F3). Relationship: `Vehicle 1 ─ * MaintenanceRecord`. Query: `orderBy('date', descending: true)` (single-field index, automatic).

## 11. Acceptance criteria

| ID | Given | When | Then |
|---|---|---|---|
| MNT-AC-01 | a vehicle with no records | the user opens its details | the maintenance section shows an empty state with "Add record" |
| MNT-AC-02 | the record form with type and date | the user saves | the record appears first in the history and in the details section |
| MNT-AC-03 | the record form | the user saves with no date, a future date, or cost "12.345" | field errors appear; nothing is saved; errors update while typing |
| MNT-AC-04 | records costing ₪450 and ₪120.50 | the history is opened | the total shows ₪570.50 and the count shows 2 |
| MNT-AC-05 | vehicle odometer 84,200 | a record at 85,000 km is saved | the vehicle's odometer becomes 85,000; a record at 80,000 leaves it unchanged |
| MNT-AC-06 | an existing record | the user edits the cost and saves | the list and total reflect the new cost |
| MNT-AC-07 | an existing record | the user deletes and confirms | it disappears and the total decreases; Cancel keeps it |
| MNT-AC-08 | type "Other" | the custom title is empty | a field error is shown |
| MNT-AC-09 | no network | the user opens history / saves | cached records are shown; failures show the network message; no crash |
| MNT-AC-10 | HE/EN, Light/Dark, small phone, 2× text | each F2 screen is shown | no overflow; correct direction; currency and dates per locale |

## 12. Edge cases

- Cost entered with comma decimal ("450,5") → accepted and normalized; more than 2 decimals rejected.
- Two records on the same date → ordered by creation time, newest first.
- Vehicle deleted while history is open → return to dashboard with a message (F1 deletes sub-collections).
- Date picker in Hebrew locale and RTL; dates stored as date-only to avoid time-zone shifts.
- Very long notes → truncated to 2 lines in the list, full in the form.
- Records without cost are excluded from the total but counted.

## 13. Implementation plan (F2)

```
lib/features/maintenance/
  domain/service_type.dart              enum shared with F3
  domain/maintenance_record.dart
  domain/maintenance_repository.dart    watchRecords(uid, vehicleId), add, update, delete
  domain/maintenance_validators.dart    date, cost parsing (₪ → agorot), titles
  domain/maintenance_summary.dart       total + count (pure)
  data/firestore_maintenance_repository.dart   batch with vehicle odometer update
  application/maintenance_list_controller.dart
  application/maintenance_form_controller.dart
  presentation/maintenance_section.dart        widget inside vehicle details
  presentation/maintenance_history_screen.dart
  presentation/maintenance_form_screen.dart
shared/formatting/ (new)               locale-aware date, km and ₪ formatters (reused by F1/F3)
test/helpers/fake_maintenance_repository.dart
test/features/maintenance/*_test.dart
integration_test/maintenance_flow_test.dart
```

Order: enum + entity + validators + summary (unit tests) → fake repo + controllers → form → history → details section → Firestore implementation + batch → integration test → l10n/responsive → screenshots.

## 14. Testing requirements

| Type | Cases |
|---|---|
| Unit | cost parsing (`"450"`, `"450.5"`, `"450,50"`, `"-1"`, `"1.234"`, empty); date boundaries (today, tomorrow); summary totals with/without cost; `fromMap` tolerance |
| Controller | empty/data/error; save/update/delete; double submit; odometer update decision |
| Widget | form validation + live re-validation; "Other" title; history order and total; delete confirm; date picker; EN/HE, Light/Dark, sizes, 2× text, a11y |
| Integration (emulators) | add vehicle → add 2 records → total correct → edit → delete → vehicle odometer updated |
| Manual | airplane mode; TalkBack on a record |

## 15. Definition of Done

Sprint DoD ([README §5](README.md#definition-of-done-applies-to-every-feature)) plus: totals verified to the agora; the vehicle details screen shows the maintenance section.

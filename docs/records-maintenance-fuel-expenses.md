# Maintenance Log, Fuel Log, Expenses: implementation notes

Sources: CarCare_PRD_MaintenanceLog_v1.0, CarCare_PRD_FuelLog_v1.0,
CarCare_PRD_Expenses_v1.0. This document records how the three features
are built, how to test them, and what still needs setup.

## 1. Screens

| Screen | File |
|---|---|
| Maintenance history (SCR-06) | `lib/features/maintenance/presentation/maintenance_history_screen.dart` |
| Maintenance record add / edit | `lib/features/maintenance/presentation/maintenance_form_screen.dart` |
| Maintenance record details | `lib/features/maintenance/presentation/maintenance_details_screen.dart` |
| Next-service suggestion (FR-036) | `lib/features/maintenance/presentation/maintenance_flows.dart` |
| Fuel log, consumption, trend | `lib/features/fuel/presentation/fuel_log_screen.dart` |
| Refuel add / edit / delete | `lib/features/fuel/presentation/fuel_form_screen.dart` |
| Expenses, monthly summary, range filter (SCR-07) | `lib/features/expenses/presentation/expenses_screen.dart` |
| Expense add / edit / delete | `lib/features/expenses/presentation/expense_form_screen.dart` |
| Dashboard quick actions, this month's expenses, consumption; vehicle details links | `lib/features/expenses/presentation/vehicle_records_overview.dart` |

## 2. Data

All records live under the vehicle, so ownership, archive and permanent
deletion work the same way as in My Garage:

```
users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}
users/{uid}/vehicles/{vehicleId}/fuel/{recordId}
users/{uid}/vehicles/{vehicleId}/expenses/{expenseId}
users/{uid}/vehicles/{vehicleId}/reminders/nextService_{recordId}
```

- Dates are calendar dates (`YYYY-MM-DD`); money is an integer number of
  agorot (₪1 = 100); litres are a number.
- Every record has `ownerId`, `vehicleId`, `createdAt`, `updatedAt`
  (server time).
- Writes go through `VehicleRecordStore`: a server read of the vehicle, then
  a transaction that checks the vehicle exists and is active. A write
  succeeds only after the server confirms it (15 s timeout). Ids are created
  once per form, so a retry never creates a duplicate.
- Fuel and maintenance costs are not copied into `expenses`. The monthly
  summary (`CostLedger`) reads all three collections, so each cost is counted
  once and edits or deletes show up immediately.
- Consumption is computed when it is read and is not stored
  (`FuelConsumption`): full refuel to full refuel, with partial litres in
  between. A refuel whose odometer went down (confirmed by the user, or lower
  than the previous refuel) ends the segment without a result and cannot
  start a new one.
- A maintenance attachment (JPG/PNG/PDF, up to 10 MB) is uploaded before the
  record is saved, to
  `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}/{random}.{ext}`
  through the existing `carcare-files` Supabase Edge Function. The record
  points at the file only after the upload succeeded. Permanent vehicle
  deletion removes the files with the rest of the vehicle's folder.

## 3. Security rules

`firestore.rules` validates the new collections: owner only, active parent
vehicle, allowed fields only, value ranges matching the forms, server
timestamps, attachment paths inside the record's own folder, and source
`manual` for records created in the form. Tests:
`test_emulator/firestore_rules_test.dart`.

The rules are **not deployed**. Until they are deployed, the production
database rejects every new maintenance, fuel and expense record. Deploying
needs approval:

```
firebase deploy --only firestore:rules --project carcare-f449a
```

## 4. Tests

```
flutter analyze
flutter test                                    # unit + widget
firebase emulators:exec --config firebase.isolated.json \
  --project demo-carcare-isolated --only firestore "flutter test test_emulator"
firebase emulators:exec --config firebase.isolated.json \
  --project carcare-f449a --only auth,firestore \
  "flutter test integration_test --flavor prod -d <android-emulator-id>"
```

- `test/features/fuel/fuel_consumption_test.dart`: consumption, trend,
  validation.
- `test/features/expenses/cost_ledger_test.dart`: ledger, monthly summary,
  no double counting.
- `test/features/maintenance/maintenance_domain_test.dart`: validation,
  ordering, next-service date, mapping.
- `test/features/records_flows_test.dart`: the flows through the screens,
  including upload failure and retry.
- `test/features/records_responsive_test.dart`: no overflow
  (small/large, he/en, 1×/2× text) and accessibility guidelines.
- `integration_test/records_flow_test.dart`: end to end on a device against
  the local emulators and the real rules.

## 5. Not included / needs setup

- File storage: the Supabase URL is empty in both environments
  (`lib/app/environments.dart`), so the app shows that attachments are not
  available, and a record can still be saved without one. This is the same
  setup that vehicle photos need.
- Next-service reminders are only created (FR-036). Listing them and sending
  notifications belong to Service Reminders.
- Records with source "invoice" are created by Invoice Scanning, which is
  not part of this work. The rules reject them from the app for now.

# Maintenance Log (MNT), Fuel & Charging Log (FUEL), Expenses (EXP)

| Feature | Status | Source PRD | Main PRD V1.2 | Responsible |
|---|---|---|---|---|
| MNT – Maintenance Log | ✅ Implemented | `CarCare_PRD_MaintenanceLog_v1.0` (13/12/2026) | FR-011 – 013, US-03, SCR-06 | Selen Amasha |
| FUEL – Fuel & Charging Log | ✅ Implemented (charging added 22/12/2026) | `CarCare_PRD_FuelLog_v1.1` (22/12/2026) | FR-017 – 019, FR-038 – 041, US-05, US-13, SCR-08, SCR-13 | Selen Amasha |
| EXP – Expenses & Monthly Summary | ✅ Implemented (charging added 22/12/2026) | `CarCare_PRD_Expenses_v1.1` (22/12/2026) | FR-014 – 016, US-04, SCR-07 | Selen Amasha |

Last checked: 22/12/2026. The three features are described together because
they share the same storage, saving rules and monthly summary. The
responsibility column follows the root `README.md`.

## 1. Shared design

All records live under the vehicle, so ownership, archive and permanent
deletion work the same way as in My Garage:

```
users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}
users/{uid}/vehicles/{vehicleId}/fuel/{recordId}
users/{uid}/vehicles/{vehicleId}/charging/{recordId}
users/{uid}/vehicles/{vehicleId}/expenses/{expenseId}
```

- Every record has `ownerId`, `vehicleId`, `createdAt` and `updatedAt`
  (server time). Dates are `YYYY-MM-DD`; money is a whole number of agorot
  (₪1 = 100).
- Writes go through `VehicleRecordStore`: a server read of the vehicle, then
  a transaction that checks that the vehicle exists and is active. A write
  succeeds only after the server confirms it (15 s limit). Ids are created
  once per form, so a retry never creates a duplicate.
- Records of an archived vehicle can be read but not added, changed or deleted.
- **Dashboard** (`lib/features/expenses/presentation/vehicle_records_overview.dart`):
  one-tap actions for a refuel and/or a charge (by vehicle type), an expense and
  maintenance; this month's expenses; the latest consumption, or the energy cost
  of a plug-in hybrid. The same file has the links from the vehicle details
  screen.

## 2. Security rules

`firestore.rules` validates the four collections: owner only, active vehicle,
allowed fields only, value ranges that match the forms, server times, and
attachment paths inside the record's own folder.

- File paths are split into segments and compared for equality; ids are never
  put into a regular expression.
- Only six collections exist under a vehicle (`maintenance`, `fuel`,
  `charging`, `expenses`, `reminders`, `invoices`); any other is denied.
- A new refuel is refused for an electric vehicle, and a new charge for a
  vehicle that cannot be charged. Existing records can still be edited and
  deleted after a type change (GAR-AC-15).
- A charge with a tariff must be home charging, and its cost must match energy ×
  tariff (up to one agora of rounding).
- Records can be deleted while the vehicle is active or is being deleted, never
  while it is archived. Permanent deletion works in batches of 400 documents.
- Dates must be real calendar dates (1900–9999). Maintenance, refuels and
  charges cannot be in the future (the rules allow for UTC+14; the app checks the local date).
  Expenses may be in the future.
- Text limits are counted in UTF-16 code units (`TextLimit`); an emoji counts
  as 2 or more.
- A maintenance record with source `invoice` is accepted only in the write that
  approves its invoice ([f7-invoice-scanning.md §3](f7-invoice-scanning.md)).

Deployment of the rules: [prd-status.md §6](prd-status.md#6-open-verification).

## 3. Maintenance Log (MNT)

| Screen | File (`lib/features/maintenance/presentation/`) |
|---|---|
| History (SCR-06), newest first, with count and total cost | `maintenance_history_screen.dart` |
| Add / edit | `maintenance_form_screen.dart` |
| Details, attachment, original invoice | `maintenance_details_screen.dart` |
| Next-service suggestion (FR-036) | `maintenance_flows.dart` |

| Field | Rule |
|---|---|
| Type | Required: periodic service, repair, inspection, part replacement, custom |
| Date | Required, not in the future |
| Odometer | Optional, 0 – 2,000,000 km |
| Description | Optional, up to 500 characters |
| Cost | Optional; 0 is allowed |
| Attachment | Optional, one file: JPG, PNG or PDF, up to 10 MB |
| Source | `manual` or `invoice`; never changes |

- The attachment is uploaded before the record is saved, to
  `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}/{random}.{ext}`
  through the `carcare-files` Edge Function. The record points at the file only
  after the upload succeeded.
- After a periodic service the app suggests a next-service reminder, 6 months
  later by default. The date can be changed and the suggestion declined. The
  reminder itself belongs to REM ([f6-service-reminders.md](f6-service-reminders.md)).
- Deleting a periodic service, or changing its type, deletes its next-service
  reminder in the same transaction.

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

Acceptance criteria MNT-AC-01 – 10 are implemented. Uploading a maintenance
attachment to the real Supabase project is not recorded as tested.

## 4. Fuel & Charging Log (FUEL)

The vehicle type decides what the user can add and which figure is shown
(FUEL-FR-11, FR-018):

| Type | Refuels | Charges | Figure |
|---|---|---|---|
| Petrol, Diesel, Hybrid | yes | no | km per litre, with trend |
| Plug-in hybrid | yes | yes | estimated energy cost per 100 km |
| Electric | no | yes | kWh per 100 km, with trend |

Records from before a type change stay listed, can be edited or deleted, and
stay in the monthly summary (GAR-AC-15).

| Screen | File (`lib/features/fuel/presentation/`) |
|---|---|
| Fuel and/or charging log (SCR-08); two tabs for a plug-in hybrid | `fuel_log_screen.dart`, `fuel_section.dart`, `charging_section.dart`, `consumption_trend.dart` |
| Refuel add / edit / delete | `fuel_form_screen.dart` |
| Charge add / edit / delete | `charging_form_screen.dart` |
| Home tariff (SCR-13, also opened from the charging form) | `lib/features/account/presentation/home_tariff_dialog.dart` |

### 4.1 Refuels

| Field | Rule |
|---|---|
| Date | Required, not in the future |
| Litres | Required, more than 0, up to 1,000, two decimals |
| Amount paid | Required, more than 0 |
| Odometer | Required, 0 – 2,000,000 km |
| Full tank | On by default |
| Lower odometer confirmed | Set when the user confirms a lower reading (§4.3) |

Consumption (`FuelConsumption`) is calculated when it is read and never stored:

- km per litre = distance between two full refuels ÷ all litres after the first
  one, including partial refuels and the closing one.
- A refuel whose odometer went down ends the segment without a result and
  cannot start a new one.
- Without a result the screen shows "Not enough data yet". A trend needs at
  least two results.

### 4.2 Charging

| Field | Stored as | Rule |
|---|---|---|
| Date | `date`, `YYYY-MM-DD` | Required, not in the future |
| Time | `time`, `HH:MM` | Required, not in the future; filled in with the current time |
| Energy | `energyKwh` | Required, more than 0, up to 1,000 kWh, two decimals |
| Location | `location`: `home`, `publicStation`, `other` | Required |
| Cost | `amountAgorot` | Required; ₪0 is free charging |
| Tariff used | `tariffPerKwh`, in 1/10,000 ₪, or null | Home charging only |
| Odometer | `odometerKm` | Required, 0 – 2,000,000 km |
| Battery before, after | `batteryBefore`, `batteryAfter` | Required, 0 – 100 %; after must be higher |
| Lower odometer confirmed | `odometerDecreaseConfirmed` | As for a refuel (§4.3) |

- **Time.** Date and time are the local time of the charge, without a time zone.
  They order several charges on one day. With the same time, the odometer and
  then the creation time decide.
- **Cost at home** = energy × home tariff, rounded to the agora. The tariff is
  one price per kWh for the account (`homeTariffPerKwh` in `users/{uid}`), more
  than ₪0 and up to ₪10, four decimals. Without one, the form asks to set it or
  to enter the amount.
- **The cost is stored with its tariff.** A new tariff does not change saved
  charges. Editing a home charge recalculates it with the tariff it was saved
  with (FUEL-AC-21).
- **Electricity consumption** (`ElectricConsumption`), electric vehicles only:
  (battery after the previous charge − battery before this one) × battery
  capacity ÷ distance × 100. There is no result without a previous charge, a
  battery capacity, a positive distance or a drop in the battery level, or next
  to a charge whose odometer went down. A missing capacity is asked for with a
  link to the vehicle form.
- **Energy cost of a plug-in hybrid** (`EnergyCost`) = all fuel and charging
  costs after the first record ÷ distance × 100, marked as an estimate. A
  confirmed lower odometer starts a new range, and only the newest range is
  shown. Fuel and electricity consumption are never shown separately.

Consumption and energy cost are calculated when read and never stored.

### 4.3 Lower odometer

`OdometerHistory` puts refuels and charges in one order. A new reading is
compared with the last record of either kind before it; a lower one must be
corrected or confirmed. A refuel has no time, so it is compared only with
earlier days. A charge is also compared with earlier charges on the same day.

### 4.4 Requirement status (PRD v1.1)

| Requirement | Status | Notes |
|---|---|---|
| FUEL-FR-01 Refuel fields | ✅ | |
| FUEL-FR-02 Non-positive values rejected | ✅ | |
| FUEL-FR-03 Lower odometer: correct or confirm | ✅ | Compared with refuels and charges |
| FUEL-FR-04, 05 Full-to-full consumption | ✅ | Shown for petrol, diesel and hybrid (FR-018) |
| FUEL-FR-06 "Not enough data yet" | ✅ | |
| FUEL-FR-07 Trend from two results | ✅ | Fuel and electricity |
| FUEL-FR-08 One tap from the dashboard | ✅ | |
| FUEL-FR-09 Refuels in the monthly summary | ✅ | |
| FUEL-FR-10 Owner only, network failure | ✅ | |
| FUEL-FR-11 Refuel, charging or both by vehicle type | ✅ | In the app and in the rules |
| FUEL-FR-12 – 14 Charging record and validation | ✅ | |
| FUEL-FR-15, 16 Charging cost, home tariff | ✅ | |
| FUEL-FR-17, 18 Electricity consumption | ✅ | |
| FUEL-FR-19 Energy cost per 100 km, plug-in hybrid | ✅ | |
| FUEL-FR-20 Charging in the monthly summary | ✅ | |

Acceptance criteria FUEL-AC-01 – 21 are covered by automated tests.

## 5. Expenses & Monthly Summary (EXP)

| Screen | File (`lib/features/expenses/presentation/`) |
|---|---|
| Expenses (SCR-07): vehicle filter, monthly summary, date range, list | `expenses_screen.dart` |
| Expense add / edit / delete | `expense_form_screen.dart` |

| Field | Rule |
|---|---|
| Amount | Required, more than 0, in ₪ |
| Date | Required; may be in the future |
| Category | Required: fuel, charging, maintenance & repairs, insurance, licensing & fees, tires, other |
| Vehicle | Required |
| Note | Optional, up to 100 characters (not in the PRD) |

- The monthly summary (`CostLedger`) reads expenses, refuels, charges and
  maintenance costs together. Nothing is copied, so each cost is counted once
  and changes show up immediately. Refuels count as fuel, charges as charging,
  maintenance costs as maintenance & repairs.
- When the user chooses fuel, charging or maintenance in the expense form, a
  note says that those records are already included.
- A month with only free charging shows ₪0, not "No data": it has a record.
- The vehicle filter also offers archived vehicles. The summary is per vehicle;
  there is no total for all vehicles, and the PRD does not ask for one.

| Requirement | Status | Notes |
|---|---|---|
| EXP-FR-01 Amount, date, category, vehicle | ✅ | |
| EXP-FR-02 Seven fixed categories | ✅ | |
| EXP-FR-03 Invalid input rejected | ✅ | |
| EXP-FR-04 Filter by vehicle and date range | ✅ | |
| EXP-FR-05 Monthly total and split by category | ✅ | |
| EXP-FR-06 "No data" for an empty month | ✅ | |
| EXP-FR-07 Refuels, charging and maintenance included | ✅ | Each counted once |
| EXP-FR-08 One tap from the dashboard | ✅ | |
| EXP-FR-09 This month's expenses on the dashboard | ✅ | |
| EXP-FR-10 Owner only, network failure | ✅ | |

Acceptance criteria EXP-AC-01 – 11 are implemented.

## 6. Tests

| File | Covers |
|---|---|
| `test/features/maintenance/maintenance_domain_test.dart` | MNT: validation, order, next-service date, mapping |
| `test/features/fuel/fuel_consumption_test.dart` | FUEL: consumption, trend, validation |
| `test/features/fuel/charging_domain_test.dart` | FUEL: tariff, charging cost, electricity consumption, energy cost, odometer order, validation |
| `test/features/charging_flows_test.dart` | Charging and the tariff through the screens, by vehicle type |
| `test/features/expenses/cost_ledger_test.dart` | EXP: summary, no double counting |
| `test/features/record_validation_test.dart` | Dates and text limits, as in the rules |
| `test/features/records_flows_test.dart` | The flows through the screens, including a failed upload and a retry |
| `test/features/records_responsive_test.dart` | Small and large phones, Hebrew and English, 2× text, accessibility |
| `test_emulator/firestore_rules_test.dart` | Security rules |
| `integration_test/records_flow_test.dart` | End to end on a device with the emulators |

Commands and current results: [README.md](README.md#tests).

## 7. Known limitations

- The rules for charging and the tariff are not deployed
  ([prd-status.md §6](prd-status.md#6-open-verification)). Until they are, no
  charge or tariff can be saved in the real project.
- Electricity consumption uses the battery percentages and the nominal capacity,
  as the PRD defines it. Rounded percentages and battery ageing affect it.
- The energy cost of a plug-in hybrid includes the full cost of the last refuel
  and charge, so it is an estimate, above all over a short distance.
- A maintenance attachment that was uploaded and then discarded in the form
  stays in storage until the vehicle is deleted.
- There are no charts for expenses; advanced charts are a future item (FR-034).
- The load-time targets and the 60-second target for adding an expense
  (EXP-NFR-01) have not been measured.

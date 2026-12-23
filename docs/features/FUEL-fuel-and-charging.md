# Fuel & Charging Log (FUEL)

| | |
|---|---|
| Feature ID | `FUEL` |
| Status | ✅ Implemented (charging added 22/12/2026). Released together with [GAR](GAR-my-garage.md); the Firestore rules for charging and the tariff are not deployed (§6) |
| Feature PRD | `CarCare_PRD_FuelLog_v1.1.docx` (22/12/2026), based on main PRD V1.2 |
| Main PRD V1.2 | FR-017 – FR-019, FR-038 – FR-041, US-05, US-13, SC-02, SC-05, SCR-08, SCR-13, NFR-15, G4, OQ-13, OQ-18, OQ-19 |
| Responsible | Selen Amasha |
| Code | `lib/features/fuel/`, `lib/features/account/presentation/home_tariff_dialog.dart` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)) |

Status legend: [README.md](../README.md#status-legend). Records under a vehicle
share one design (storage, saving rules, dashboard section):
[architecture.md §7](../architecture/architecture.md#7-records-under-a-vehicle).

## 1. Scope

**Included (PRD §3.1):** refuels with litres, amount, odometer and "full tank";
rejection of non-positive values and handling of a lower odometer;
full-to-full consumption; consumption trend; charges with kWh, location,
odometer and battery before and after; charging cost by home tariff or amount
paid; electricity consumption from the battery levels and capacity; estimated
energy cost per 100 km for a plug-in hybrid; SCR-08 by vehicle type; one-tap
refuel and/or charge from the dashboard.

**Not included (PRD §3.2):** advanced charts (FR-034, future); automatic
connection to the car; offline mode.

**Depends on:** [GAR](GAR-my-garage.md) (vehicle type, battery capacity).
Refuels and charges feed the monthly summary of [EXP](EXP-expenses.md) and the
cost data of the [AI assistant](AI-ai-assistant.md).

The vehicle type decides what the user can add and which figure is shown
(FUEL-FR-11, FR-018):

| Type | Refuels | Charges | Figure |
|---|---|---|---|
| Petrol, Diesel, Hybrid | yes | no | km per litre, with trend |
| Plug-in hybrid | yes | yes | estimated energy cost per 100 km |
| Electric | no | yes | kWh per 100 km, with trend |

Records from before a type change stay listed, can be edited or deleted, and
stay in the monthly summary (GAR-AC-15).

## 2. Screens

| Screen | File (`lib/features/fuel/presentation/` unless noted) |
|---|---|
| Fuel and/or charging log (SCR-08); two tabs for a plug-in hybrid | `fuel_log_screen.dart`, `fuel_section.dart`, `charging_section.dart`, `consumption_trend.dart` |
| Refuel add / edit / delete | `fuel_form_screen.dart` |
| Charge add / edit / delete | `charging_form_screen.dart` |
| Home tariff (SCR-13, also opened from the charging form) | `lib/features/account/presentation/home_tariff_dialog.dart` |
| One-tap refuel / charge, latest consumption or energy cost on the dashboard | `lib/features/expenses/presentation/vehicle_records_overview.dart` |

## 3. Implementation

### 3.1 Refuels

- **Time.** A refuel has a required date and time (the refuel time, FuelRecord
  in main PRD §11, FUEL §9.1), stored like a charge's (§3.2). They order
  several refuels on one day. With the same time, the odometer and then the
  creation time decide.

Consumption (`FuelConsumption`) is calculated when it is read and never stored:

- km per litre = distance between two full refuels ÷ all litres after the first
  one, including partial refuels and the closing one.
- A refuel whose odometer went down ends the segment without a result and
  cannot start a new one.
- Without a result the screen shows "Not enough data yet". A trend needs at
  least two results.

### 3.2 Charging

- **Time.** Date and time are the local time of the charge, without a time zone.
  They order several charges on one day. With the same time, the odometer and
  then the creation time decide. Refuels use the same rule (§3.1).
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

### 3.3 Lower odometer

`OdometerHistory` puts refuels and charges in one order, by date and time; in
the same minute by odometer, a refuel before a charge with the same reading. A
new refuel or charge is compared with the last record of either kind before its
date and time, earlier records of the same day included; a lower reading must
be corrected or confirmed. A record in the same minute has no known order and
is not compared.

## 4. Data and security rules

`users/{uid}/vehicles/{vehicleId}/fuel/{recordId}` (`FuelRecord`,
`domain/fuel_record.dart`):

| Field | Stored as | Rule |
|---|---|---|
| Date | `date`, `YYYY-MM-DD` | Required, not in the future |
| Time | `time`, `HH:MM` | Required, not in the future; filled in with the current time |
| Litres | `liters` | Required, more than 0, up to 1,000, two decimals |
| Amount paid | `amountAgorot` | Required, more than 0 |
| Odometer | `odometerKm` | Required, 0 – 2,000,000 km |
| Full tank | `fullTank` | On by default |
| Lower odometer confirmed | `odometerDecreaseConfirmed` | Set when the user confirms a lower reading (§3.3) |

`users/{uid}/vehicles/{vehicleId}/charging/{recordId}` (`ChargingRecord`,
`domain/charging_record.dart`):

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
| Lower odometer confirmed | `odometerDecreaseConfirmed` | As for a refuel (§3.3) |

The home tariff is stored in `users/{uid}` as `homeTariffPerKwh`
([account-and-settings.md](../architecture/account-and-settings.md#2-settings-screen-scr-13)).

`firestore.rules` (in addition to the shared record rules in
[architecture.md §5](../architecture/architecture.md#5-security-rules)):
- owner only, active vehicle, allowed fields only, value ranges that match the
  forms, server times;
- a new refuel is refused for an electric vehicle, and a new charge for a
  vehicle that cannot be charged. Existing records can still be edited and
  deleted after a type change (GAR-AC-15);
- a charge with a tariff must be home charging, and its cost must match energy ×
  tariff (up to one agora of rounding);
- refuels and charges cannot be in the future (the rules allow for UTC+14; the
  app checks the local date).

## 5. Tests

| File | Covers |
|---|---|
| `test/features/fuel/fuel_consumption_test.dart` | Consumption, trend, validation, refuel date and time mapping |
| `test/features/fuel/charging_domain_test.dart` | Tariff, charging cost, electricity consumption, energy cost, odometer order (several refuels and charges on one day), validation |
| `test/features/charging_flows_test.dart` | Charging and the tariff through the screens, by vehicle type |
| `test/features/record_validation_test.dart` | Dates and text limits, as in the rules (shared with MNT and EXP) |
| `test/features/records_flows_test.dart` | The flows through the screens (shared with MNT and EXP) |
| `test/features/records_responsive_test.dart` | Small and large phones, Hebrew and English, 2× text, accessibility (shared) |
| `test_emulator/firestore_rules_test.dart` | Security rules |
| `integration_test/records_flow_test.dart` | End to end on a device with the emulators (shared) |

FUEL-AC-01 – 21 are covered by automated tests. Commands and current results:
[README.md](../README.md#tests).

## 6. Setup and operations

The rules for charging and the tariff (22/12/2026) and for the refuel time
(23/12/2026) are **not deployed**
([prd-status.md §6](../prd-status.md#6-open-verification)). Until they are, no
charge or tariff can be saved in the real project, and older rules refuse a
refuel with `time`, so no refuel can be saved either. Deploying needs approval
([architecture.md §5](../architecture/architecture.md#5-security-rules)).

## 7. Decisions

No team decisions are recorded for this feature beyond the vehicle-type
decisions in [GAR §7](GAR-my-garage.md#7-decisions). Implementation choices
visible in the code:

- Refuels and charges are stored in separate collections (`fuel`, `charging`).
- Refuels and charges store a local date and time (`YYYY-MM-DD`, `HH:MM`) to
  order several records on one day (D-11 in [prd-status.md](../prd-status.md),
  resolved 23/12/2026). The refuel time was added without migration: there was
  no refuel data to keep, and a refuel without `time` is refused by the rules
  and not read by the app.
- The tariff is one price per kWh for the account; the cost of a home charge is
  stored with the tariff it used.
- Only the newest range is shown for the energy cost of a plug-in hybrid.

## 8. Known limitations

- Electricity consumption uses the battery percentages and the nominal capacity,
  as the PRD defines it. Rounded percentages and battery ageing affect it.
- The energy cost of a plug-in hybrid includes the full cost of the last refuel
  and charge, so it is an estimate, above all over a short distance.
- There are no charts; advanced charts are a future item (FR-034).
- The load-time target (FUEL-NFR-03) and the 15 s target (FUEL-NFR-06) have not
  been measured.

## 9. Requirement status (PRD v1.1)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| FUEL-FR-01 Refuel fields | ✅ | With the required refuel date and time (§9.1 data, D-11) |
| FUEL-FR-02 Non-positive values rejected | ✅ | |
| FUEL-FR-03 Lower odometer: correct or confirm | ✅ | Compared with refuels and charges before it, the same day included |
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

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| FUEL-AC-01 – FUEL-AC-21 | ✅ | Automated tests |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| FUEL-NFR-01 No result without the data it needs (NFR-15) | ✅ | Unit tests |
| FUEL-NFR-02 Calculation unit tests (G4) | ✅ | `fuel_consumption_test.dart`, `charging_domain_test.dart` |
| FUEL-NFR-03 Performance, SCR-08 in 3 s | Not measured | |
| FUEL-NFR-04 TLS, owner-only rules | ✅ | Rules tests |
| FUEL-NFR-05 Server confirmation, no duplicates | ✅ | |
| FUEL-NFR-06 Weak connection, 15 s | 🟡 | Implemented; not measured on a real network |
| FUEL-NFR-07 Accessibility | 🟡 | Automated accessibility checks pass; no TalkBack walkthrough recorded |
| FUEL-NFR-08 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

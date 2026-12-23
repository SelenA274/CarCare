# Expenses & Monthly Summary (EXP)

| | |
|---|---|
| Feature ID | `EXP` |
| Status | ✅ Implemented (charging category added 22/12/2026) |
| Feature PRD | `CarCare_PRD_Expenses_v1.1.docx` (22/12/2026), based on main PRD V1.2 |
| Main PRD V1.2 | FR-014 – FR-016, US-04, SC-01, SCR-07, SCR-02, G3, OQ-14, OQ-19 |
| Responsible | Selen Amasha |
| Code | `lib/features/expenses/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)) |

Status legend: [README.md](../README.md#status-legend). Records under a vehicle
share one design (storage, saving rules, dashboard section):
[architecture.md §7](../architecture/architecture.md#7-records-under-a-vehicle).

## 1. Scope

**Included (PRD §3.1):** an expense with a positive amount, date, category and
vehicle, in ₪; seven fixed categories; filter by vehicle and date range; a
monthly summary per vehicle and category that includes refuels, charges and
maintenance; SCR-07; this month's expenses and a one-tap "add expense" on the
dashboard.

**Not included (PRD §3.2):** custom categories and advanced charts (FR-034,
future); currencies other than ₪; offline mode.

**Depends on:** [GAR](GAR-my-garage.md). The summary reads the records of
[MNT](MNT-maintenance-log.md) and [FUEL](FUEL-fuel-and-charging.md).

## 2. Screens

| Screen | File (`lib/features/expenses/presentation/`) |
|---|---|
| Expenses (SCR-07): vehicle filter, monthly summary, date range, list | `expenses_screen.dart` |
| Expense add / edit / delete | `expense_form_screen.dart` |
| This month's expenses on Home; links from My car and SCR-05 | `vehicle_records_overview.dart` |

## 3. Implementation

- The monthly summary (`CostLedger`) reads expenses, refuels, charges and
  maintenance costs together. Nothing is copied, so each cost is counted once
  and changes show up immediately. Refuels count as fuel, charges as charging,
  maintenance costs as maintenance & repairs.
- When the user chooses fuel, charging or maintenance in the expense form, a
  note says that those records are already included.
- A month with only free charging shows ₪0, not "No data": it has a record.
- The vehicle filter also offers archived vehicles. The summary is per vehicle;
  there is no total for all vehicles, and the PRD does not ask for one.
- The AI assistant uses the same cost ledger for its totals
  ([AI §7](AI-ai-assistant.md#7-decisions), D8).

## 4. Data and security rules

`users/{uid}/vehicles/{vehicleId}/expenses/{expenseId}`:

| Field | Rule |
|---|---|
| Amount | Required, more than 0, in ₪ (stored in agorot) |
| Date | Required; may be in the future |
| Category | Required: fuel, charging, maintenance & repairs, insurance, licensing & fees, tires, other |
| Vehicle | Required |
| Note | Optional, up to 100 characters (not in the PRD) |

`firestore.rules` (in addition to the shared record rules in
[architecture.md §5](../architecture/architecture.md#5-security-rules)): owner
only, active vehicle, allowed fields only, the seven categories, value ranges
that match the form, server times. Unlike maintenance, refuels and charges,
expenses may be in the future.

## 5. Tests

| File | Covers |
|---|---|
| `test/features/expenses/cost_ledger_test.dart` | Summary, no double counting |
| `test/features/record_validation_test.dart` | Dates and text limits, as in the rules (shared with MNT and FUEL) |
| `test/features/records_flows_test.dart` | The flows through the screens (shared) |
| `test/features/records_responsive_test.dart` | Small and large phones, Hebrew and English, 2× text, accessibility (shared) |
| `test_emulator/firestore_rules_test.dart` | Security rules |
| `integration_test/records_flow_test.dart` | End to end on a device with the emulators (shared) |

Commands and current results: [README.md](../README.md#tests).

## 6. Setup and operations

No setup of its own. The "Charging" category needs the Firestore rules of
22/12/2026, which are not deployed
([prd-status.md §6](../prd-status.md#6-open-verification)).

## 7. Decisions

No team decisions are recorded for this feature. The optional note is an
addition the PRD does not mention ([prd-status.md §3](../prd-status.md#3-requirements-implemented-differently)).

## 8. Known limitations

- There are no charts for expenses; advanced charts are a future item (FR-034).
- There is no total across all vehicles.
- The load-time target (EXP-NFR-02) and the 60-second target for adding an
  expense (EXP-NFR-01) have not been measured.

## 9. Requirement status (PRD v1.1)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| EXP-FR-01 Amount, date, category, vehicle | ✅ | |
| EXP-FR-02 Seven fixed categories | ✅ | |
| EXP-FR-03 Invalid input rejected | ✅ | |
| EXP-FR-04 Filter by vehicle and date range | ✅ | |
| EXP-FR-05 Monthly total and split by category | ✅ | |
| EXP-FR-06 "No data" for an empty month | ✅ | |
| EXP-FR-07 Refuels, charging and maintenance included | ✅ | Each counted once |
| EXP-FR-08 One tap from the dashboard | ✅ | Two taps since 23/12/2026: Add → expense (D-13) |
| EXP-FR-09 This month's expenses on the dashboard | ✅ | |
| EXP-FR-10 Owner only, network failure | ✅ | |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| EXP-AC-01 – EXP-AC-11 | ✅ | Implemented; covered by the tests in §5 |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| EXP-NFR-01 Median time to add an expense ≤ 60 s (G3) | Not measured | |
| EXP-NFR-02 Performance, SCR-07 in 3 s | Not measured | |
| EXP-NFR-03 TLS, owner-only rules | ✅ | Rules tests |
| EXP-NFR-04 Server confirmation, no duplicates | ✅ | |
| EXP-NFR-05 Usability: required fields marked, errors next to the field | ✅ | |
| EXP-NFR-06 Weak connection, 15 s | 🟡 | Implemented; not measured on a real network |
| EXP-NFR-07 Accessibility | 🟡 | Automated accessibility checks pass; no TalkBack walkthrough recorded |
| EXP-NFR-08 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

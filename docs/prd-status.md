# PRD status and discrepancies

Comparison of the current official PRDs with the code. Checked on
**22/12/2026** (commit `5715760` with the My Garage v1.1 and Fuel & Charging
v1.1 changes of the same day, since committed as `5fb13f9`). Re-checked on
**23/12/2026** against commit `3125fcd` while the documentation was
reorganized: every PRD was read again, requirement IDs were compared, file
paths and key values in the documents were compared with the code, and §3 D-11,
D-12 and §5 were added. Later on **23/12/2026** (branch
`fix/prd-discrepancies`) D-11 was implemented, D-12 was reviewed against main
PRD V1.2 and REM v1.0, and the references of §5 were corrected; the tests were
re-run ([README.md](README.md#tests)).

Sources (Hebrew `.docx`, kept outside the repository): main PRD **V1.2**;
My Garage, Fuel & Charging Log and Expenses **v1.1**; Maintenance Log, Service
Reminders, Invoice Scanning and AI Assistant **v1.0**. File names:
[README.md](README.md#official-prds). Status legend:
[README.md](README.md#status-legend).

This document reports differences. It does not decide which side is right.

## 1. Main PRD requirements

| Requirement | Topic | Status | Notes |
|---|---|---|---|
| FR-001 – FR-003 | Registration, sign-in, password reset | ✅ | The page for an expired reset link is hosted by Firebase and was shown in English only (12/12/2026) |
| FR-004 | Profile, display name, sign-out | ✅ | |
| FR-005 | Account deletion | ✅ | The device test passed on 22/12/2026 on an Android emulator with local Firebase emulators |
| FR-006 | Add vehicle | ✅ | Vehicle type, powertrain and battery capacity added on 22/12/2026 (D-01) |
| FR-007 | Edit vehicle, odometer | ✅ | Including the vehicle type |
| FR-008 – FR-010 | Photo, archive, permanent deletion | ✅ | |
| FR-011 – FR-013 | Maintenance records, details and file, history | ✅ | |
| FR-014 | Add expense | ✅ | Seven categories |
| FR-015 | Filter expenses by vehicle and date range | ✅ | |
| FR-016 | Monthly summary | ✅ | Expenses, refuels, charges and maintenance, each counted once |
| FR-017, FR-018 | Refuelling, full-to-full consumption | ✅ | By vehicle type: no refuelling for electric, no km per litre for electric and plug-in hybrid |
| FR-019 | Consumption trend | ✅ | Fuel and electricity |
| FR-020 – FR-024 | Reminders, notifications, completion, permission | ✅ | |
| FR-025 | AI assistant | 🟡 | Implemented; real answers not evaluated |
| FR-026 | AI failure handling | ✅ | |
| FR-027, FR-028 | Comparison of two models | – | Cancelled in main PRD V1.1 |
| FR-029 | Invoice scanning | 🟡 | Implemented; accuracy on real printed invoices not tested (INV-AC-09) |
| FR-030 | Confirmation before saving | ✅ | |
| FR-031 | History analysis | 🟡 | Implemented; real answers not evaluated |
| FR-032, FR-033 | Network errors, central sync | ✅ | |
| FR-034 | Custom categories, advanced charts, Google/Apple sign-in | – | Future; not part of the MVP |
| FR-035 – FR-037 | Overdue, next-service suggestion, invoice privacy notice | ✅ | |
| FR-038 | Charging log | ✅ | |
| FR-039 | Charging cost and home tariff | ✅ | |
| FR-040 | Electricity consumption | ✅ | |
| FR-041 | Energy cost per 100 km, plug-in hybrid | ✅ | |

The status of each feature requirement (`GAR-FR-01` …) is in the feature
documents ([README.md](README.md#features)), §9 of each.

## 2. Requirements added on 22/12/2026

All of them are implemented in the app and in `firestore.rules`. The rules are
**not deployed** (§6). My Garage and Fuel & Charging are released together
(decided 22/12/2026).

| # | PRD requirement | Implementation |
|---|---|---|
| D-01 | **Vehicle type** (mandatory, five values), powertrain for hybrids, optional battery capacity. (FR-006, GAR-FR-01/02/13, GAR-AC-13/14) | Stored in `fuelType`, `powertrain` and `batteryCapacityKwh`; see [GAR §4](features/GAR-my-garage.md#4-data-and-security-rules) |
| D-02 | **Charging**: charging records, cost by home tariff or amount paid, electricity consumption, energy cost for plug-in hybrids, tariff in settings. (FR-038 – 041, FUEL-FR-11 – 20, SCR-08, SCR-13) | Collection `charging` and the account's home tariff; see [FUEL](features/FUEL-fuel-and-charging.md) |
| D-03 | **Seven expense categories**, including "Charging". (FR-014, FR-016, EXP-FR-01/02/07, EXP-AC-05/11) | See [EXP](features/EXP-expenses.md) |

There is no existing vehicle data that needs migration (decided 22/12/2026), so
a vehicle without a type is treated as invalid; see
[GAR §8](features/GAR-my-garage.md#8-known-limitations).

## 3. Requirements implemented differently

| # | PRD | Code | Note |
|---|---|---|---|
| D-04 | Files are stored in Firebase **Cloud Storage** (main PRD §11, GAR, MNT and INV §9) | **Supabase Storage**, reached only through the `carcare-files` Edge Function | Cloud Storage needs the paid Blaze plan, which the team declined. Access is still limited to the owner ([architecture.md §8](architecture/architecture.md#8-files)). |
| D-05 | No separate server; everything on the Spark plan (main PRD §11) | One Supabase Edge Function and a Postgres quota table | Follows from D-04 |
| D-06 | The User entity holds email, display name, preferred language, home tariff, AI consent and times | `users/{uid}` holds the AI consent with its time and the home tariff. Email and display name are in Firebase Authentication; the language is stored on the device | The chosen language does not follow the user to another device |
| D-07 | The Invoice entity holds the extracted fields | The confirmed values are stored only in the maintenance record; the invoice stores its file, status and record link | |
| D-08 | The Reminder entity lists the ids of scheduled notifications (optional in the REM PRD) | Not stored; the ids are calculated from the reminder | Prevents duplicates without stored ids |
| D-09 | The consent answer is stored (yes/no) and "not shown again" (INV-FR-08) | After "yes" the notice is not shown again. After "no" it is shown at the next scan | Decision D2 in [INV §7](features/INV-invoice-scanning.md#7-decisions); needs confirmation |
| D-10 | Vehicle photo "by NFR-16": JPG, PNG or PDF (GAR §9.1) | JPG and PNG only | A PDF cannot be shown as a photo |
| D-11 | The FuelRecord entity has a required **refuel time** ("זמן תדלוק"; main PRD §11, FUEL §9.1) | **Resolved 23/12/2026.** A refuel stores a date and a local time (`date` `YYYY-MM-DD`, `time` `HH:MM`), like a charge ("זמן טעינה"). The form asks for both, the list shows both, and refuels and charges are ordered by date and time; the lower-odometer check compares earlier records of the same day too ([FUEL §3.3](features/FUEL-fuel-and-charging.md#33-lower-odometer)). The rules require `time`. No migration: there was no refuel data | Read as a time of day because the PRD lists "זמן תדלוק" and "זמן טעינה" side by side and the charge already had one. Rules not deployed (§6) |
| D-12 | Reminder states **active / completed / cancelled / past (overdue)** (main PRD §11, figure 3; REM §9.1) | Stored states **active / completed / cancelled**; "past (overdue)" is calculated when read from the due date, not stored. `cancelled` means turned off by the user and can be turned on again (REM-FR-01); a reminder whose source date is removed is deleted, not cancelled | **Reviewed 23/12/2026: no change needed.** Every behaviour the PRDs require of the overdue state is met: shown as "Overdue" in the list and on the dashboard, no new notification, and a reminder created with a past date is overdue at once (FR-035, REM-FR-07, REM-AC-05, US-06 AC5). A stored state would need a server job to change it when the date passes (none on the Spark plan, D-05) or would go stale on the device. The data model is the PRD's proposed model, not a storage requirement ([REM §3.1](features/REM-service-reminders.md#31-reminders)) |
| D-13 | An expense and maintenance are one tap from the dashboard (EXP-FR-08, MNT-NFR-06) | Two taps: Add → expense / maintenance. Refuel and charge stay one tap on Home | Approved with the [navigation](architecture/navigation.md), 23/12/2026; the PRDs still need the change |
| D-14 | The dashboard shows up to three upcoming reminders (REM-FR-09) | Every overdue reminder and the nearest upcoming one; the full list is in My car | As D-13 |
| D-15 | The assistant and invoice scanning open from the dashboard, and are not offered without an AI service (AI-FR-10, INV-FR-11) | The assistant is in Services and scanning in Add. Both are always shown; without an AI service they explain that they are not available | As D-13 |

Additions that the PRDs do not mention: a total limit of 100 MB of files per
user, an optional note on an expense, at most 10 AI requests per minute from
one app, and exact-alarm permission for reminders.

## 4. Conflicts that need a decision

| # | Conflict | Sources | Who decides |
|---|---|---|---|
| C-01 | **Feature ownership. Decided 22/12/2026: the root `README.md` is correct** (Selen = GAR, MNT, FUEL, EXP; Lana = REM, INV, AI). The PRD title pages still say Selen = GAR, MNT, REM; Lana = FUEL, EXP, INV, AI (re-read 23/12/2026: unchanged in FUEL v1.1 and EXP v1.1). | PRD title pages; `README.md` "Team"; Git history | Decided; PRD owners may correct the title pages |
| C-02 | **Approval of Firebase and Gemini.** The main PRD V1.2 marks both as PROPOSED, waiting for the lecturer (OQ-02, OQ-06). The feature PRDs say the lecturer approved them. | Main PRD §11, §15; feature PRDs §1, §3 | Team |
| C-03 | **Location features.** The main PRD V1.2 §12 says location-based features were approved and are described in separate PRDs. No such PRD is in the PRD folder and the code has no location feature. **28/12/2026:** resolved for the Garage Finder ([GRF](features/GRF-garage-finder.md)). **30/12/2026:** and for the Fuel Station Finder ([FSF](features/FSF-fuel-station-finder.md)). | Main PRD §12 and change log | Team: supply the PRDs or remove the text |
| C-04 | **Implementation status in the PRDs.** All seven feature PRDs, including v1.1 of 22/12/2026, say the feature is planned and not implemented as of 13/12/2026. | Feature PRDs §1 | PRD owners |
| C-05 | **Source version.** The MNT, REM, INV and AI PRDs are based on main PRD V1.1, not V1.2. The MNT PRD does not mention charging; the AI PRD does not say whether charging data is analysed. Decided 22/12/2026: the assistant gets charging costs, and electricity totals with questions only ([AI §7](features/AI-ai-assistant.md#7-decisions), D10). | Feature PRDs §1 | PRD owners |

## 5. Statements outside `docs/` that needed correcting

Corrected on 23/12/2026 (branch `fix/prd-discrepancies`), comments only:

| File | Was | Now |
|---|---|---|
| `lib/features/reminders/data/local_reminder_notifier.dart` | `docs/f6-g5-notification-testing.md` | `docs/features/REM-service-reminders.md` §5.2 |
| `lib/shared/brand/car_care_logo.dart` | "exported as SVG in docs/brand/" | Sentence removed: the folder never existed |
| `supabase/storage_policies.sql`, `supabase/file_quota.sql` | "NOT APPLIED", `docs/f1-my-garage.md` | Applied; `architecture/environments.md` and `architecture/architecture.md` §8 |
| `supabase/functions/carcare-files/index.ts` | "NOT DEPLOYED", `docs/f1-my-garage.md` | Deployed; same documents |
| `lib/main.dart`, `lib/app/environment/app_environment.dart`, `lib/app/environment/environments.dart`, `android/app/build.gradle.kts`, `.vscode/launch.json`, `test/app/environment_test.dart`, `integration_test/gemini_smoke_test.dart` | `docs/environments.md` | `docs/architecture/environments.md` |
| `lib/app/environment/environments.dart` | `docs/f7-invoice-scanning.md` §6 | `docs/features/INV-invoice-scanning.md` §6 |
| `lib/shared/data/vehicle_record_store.dart` | "F1 (docs/f1-my-garage.md §2)" | "GAR (docs/architecture/architecture.md §6)" |
| `integration_test/auth_flow_test.dart` | `docs/phase1.md` | `docs/architecture/account-and-settings.md`, history in `docs/archive/phase1.md` |
| `integration_test/gemini_invoice_extraction_test.dart`, `test/features/invoices/invoice_fixtures_test.dart`, `test/shared/ai_test.dart`, `test/fixtures/invoices/expected.json`, `integration_test/fixtures/invoice_fixtures.g.dart` | `docs/f7-invoice-scanning.md` §5.2 (and "F7") | `docs/features/INV-invoice-scanning.md` §5.2 ("INV") |

`file_quota.sql` and `index.ts` were not in the first list; they had the same
stale status.

Still open: the legacy numbers "F1", "F2", "F6" … remain in other code
comments, test names and `firestore.rules` (about 30 places), and in the
binary invoice fixtures and the bug ID `BUG-F7-01`. They are not paths; see
[README.md](README.md#legacy-numbers).

## 6. Open verification

| Item | Requirement | State |
|---|---|---|
| At least 10 real printed invoices, 70 % of readable fields correct | INV-AC-09, INV-NFR-01, G7 | Not done; needs invoices |
| 20-question check of real assistant answers | AI-NFR-05, NFR-13 | Not done |
| 95 % of list screens load within 3 s | NFR-01 | Not measured |
| 15 s limit on a weak real network | NFR-11 | Implemented, not measured |
| Median time to add an expense ≤ 60 s | EXP-NFR-01, G3 | Not measured |
| TalkBack walkthrough | NFR-07 | No record; automated accessibility checks pass |
| Device integration tests on a physical phone | – | Passed on an Android emulator on 22/12/2026 (16 tests); not run on a physical phone |
| Account deletion against the real Firebase and Supabase projects | FR-005 | Not run. The device test passed with local Firebase emulators on 22/12/2026 |
| Which version of `firestore.rules` is live | NFR-03 | Not checked in this review. The file changed on 16/12/2026 (the owner may delete `users/{uid}`) and on 22/12/2026 (vehicle type, charging, home tariff); no deployment after either change is recorded. Without the first, account deletion fails. Without the second, **no vehicle, charge or tariff can be saved with the current app**. The change of 23/12/2026 (refuel `time`, D-11) must be deployed too, or **no refuel can be saved** |
| 10 MB files, quota and cleanup on the real Supabase project | NFR-16 | Not done, see [environments.md](architecture/environments.md#supabase-file-storage-setup) step 6 |
| App Check rejection by the real server (TC-23) | – | Blocked, see [INV §5.2.7](features/INV-invoice-scanning.md#527-blocked-not-yet-run-and-the-inputs-they-need) |
| Release build with Play Integrity | – | Not set up; AI does not work in release builds |
| iOS build | main PRD §12 | Not possible without macOS; not required for the demo |

# CarCare documentation

Index of the project documentation. Last full review against the PRDs and the
code: **22/12/2026**. Reorganized on **23/12/2026** to follow the official
PRDs: one document per feature, named by its official ID; the PRDs and the
documents were compared again against commit `3125fcd`
([prd-status.md](prd-status.md)).

```
docs/
├── features/        one document per official feature (GAR, MNT, EXP, FUEL, REM, INV, AI, GRF, FMC, FSF)
├── architecture/    architecture, navigation, environment, account and settings
├── archive/         historical documents, not updated
├── evidence/        screenshots and test output used by the documents
├── prd-status.md    status of the main PRD, PRD ↔ code discrepancies, open verification
└── README.md        this index
```

## Status legend

Used in every document:

| Status | Meaning |
|---|---|
| ✅ Implemented | In the code and covered by automated tests |
| 🟡 Partial | Part of the requirement is missing, or an acceptance check is still open |
| ⏳ Not implemented | Required by the current PRD; no code exists |
| Open | A check required by the PRD that has not been done or not met (for example real invoices) |
| Not measured | A performance or usability target that needs a measurement on a device; no result is recorded |

"Implemented" does not mean measured on a real device. Open measurements are
listed in [prd-status.md §6](prd-status.md#6-open-verification).

## Features

The feature IDs are the requirement prefixes of the official PRDs
(`GAR-FR-01`, `MNT-AC-03` …).

| ID | Feature | Feature PRD | Responsible | Status | Documentation |
|---|---|---|---|---|---|
| GAR | My Garage – Vehicle Management | v1.1 (22/12/2026) | Selen Amasha | ✅ | [features/GAR-my-garage.md](features/GAR-my-garage.md) |
| MNT | Maintenance Log | v1.0 (13/12/2026) | Selen Amasha | ✅ | [features/MNT-maintenance-log.md](features/MNT-maintenance-log.md) |
| EXP | Expenses & Monthly Summary | v1.1 (22/12/2026) | Selen Amasha | ✅ | [features/EXP-expenses.md](features/EXP-expenses.md) |
| FUEL | Fuel & Charging Log | v1.1 (22/12/2026) | Selen Amasha | ✅ | [features/FUEL-fuel-and-charging.md](features/FUEL-fuel-and-charging.md) |
| REM | Service Reminders | v1.0 (13/12/2026) | Lana Safadi | ✅ | [features/REM-service-reminders.md](features/REM-service-reminders.md) |
| INV | Invoice Scanning | v1.0 (13/12/2026) | Lana Safadi | 🟡 INV-AC-09 (real printed invoices) not met | [features/INV-invoice-scanning.md](features/INV-invoice-scanning.md) |
| AI | AI Assistant & History Analysis | v1.0 (13/12/2026) | Lana Safadi | 🟡 Real answers not evaluated (AI-NFR-05) | [features/AI-ai-assistant.md](features/AI-ai-assistant.md) |
| GRF | Garage Finder | v1.0 | Selen Amasha | 🟡 Device checks open | [features/GRF-garage-finder.md](features/GRF-garage-finder.md) |
| FMC | Find My Car | v1.0 (27/12/2026) | Lana Safadi | 🟡 Implemented; device checks done, approximate location and TalkBack swipe not tested on a device; account-deletion limitation open | [features/FMC-find-my-car.md](features/FMC-find-my-car.md) |
| FSF | Fuel Station Finder | v1.0 | Selen Amasha | 🟡 Some device checks open | [features/FSF-fuel-station-finder.md](features/FSF-fuel-station-finder.md) |

The responsibilities follow the root `README.md`, which is authoritative for
them (decided 22/12/2026). The PRD title pages show a different division
([prd-status.md](prd-status.md#4-conflicts-that-need-a-decision), C-01). For
everything else the current PRDs are authoritative.

### Structure of a feature document

All feature documents use the same sections:

| § | Section | Content |
|---|---|---|
| – | Header table | Feature ID, status, feature PRD and version, main PRD references, responsible, code folder, last check |
| 1 | Scope | Included and not included (PRD §3), dependencies on other features |
| 2 | Screens | Screens (SCR-xx) and the files that implement them |
| 3 | Implementation | How the feature works |
| 4 | Data and security rules | Firestore fields and `firestore.rules` |
| 5 | Tests | Test files, recorded results with their dates |
| 6 | Setup and operations | Deployment, configuration, operational notes |
| 7 | Decisions | Team decisions (D1 …) and why |
| 8 | Known limitations | |
| 9 | Requirement status | Functional requirements, acceptance criteria and non-functional requirements of the feature PRD |

The infrastructure shared by several features (saving rules, records under a
vehicle, file service and quota, AI layer) is in
[architecture/architecture.md](architecture/architecture.md), not repeated in
the feature documents.

## Architecture and shared documents

| Document | Content |
|---|---|
| [prd-status.md](prd-status.md) | Status of every main-PRD requirement, PRD ↔ code discrepancies, open decisions and open verification |
| [architecture/architecture.md](architecture/architecture.md) | Layers, screens and navigation, data model, security rules, saving rules, records under a vehicle, files and quota, AI layer |
| [architecture/navigation.md](architecture/navigation.md) | Bottom bar, what each page holds, empty states, rules for new features, acceptance criteria |
| [architecture/environments.md](architecture/environments.md) | The single environment, running the app, emulators, configuration, safety checks, Supabase setup, test commands |
| [architecture/account-and-settings.md](architecture/account-and-settings.md) | Registration, sign-in, password reset, settings, account deletion (main PRD FR-001 – FR-005; no feature PRD) |

## Historical documents

Kept as submission evidence in [archive/](archive/). They describe the project
at their date and are **not** updated; each one starts with a note that points
to the current documents. Only their links were adjusted when they were moved
(23/12/2026).

| Document | Date | Content |
|---|---|---|
| [archive/phase1.md](archive/phase1.md) | 12/12/2026 | Milestone 1: setup and authentication |
| [archive/sprint01/README.md](archive/sprint01/README.md) | 13/12/2026 | Sprint 01 review, feature selection, plan and design system |
| [PRD-F1-my-garage.md](archive/sprint01/PRD-F1-my-garage.md), [PRD-F2-maintenance-log.md](archive/sprint01/PRD-F2-maintenance-log.md), [PRD-F3-service-reminders.md](archive/sprint01/PRD-F3-service-reminders.md) | 13/12/2026 | Planning drafts, superseded by the official PRDs |

### Legacy numbers

The "F" numbers are not official and are no longer used in current documents.
They remain in the historical documents, in code comments, in
`firestore.rules`, in the bug ID `BUG-F7-01` and in evidence file names:

| ID | In implementation notes, code and file names | In `archive/sprint01/` drafts |
|---|---|---|
| GAR | F1 | F1 |
| MNT | F2 | F2 |
| FUEL | no fixed number | – |
| EXP | no fixed number | – |
| REM | F6 (F3 in some early notes) | **F3** |
| INV | F7 | – |
| AI | F8 | – |

## Evidence

Screenshots and test output in [evidence/](evidence/), 12–15/12/2026. Not edited.

| Evidence | Used by |
|---|---|
| `d4-hosted-reset-invalid-link.jpg` | [archive/phase1.md §5](archive/phase1.md) |
| `scr01-android-he.png` | [archive/phase1.md §8](archive/phase1.md) |
| `f7-test01-1-…` to `f7-test01-8-….png`, `f7-test01-logcat-*.txt` | [INV §5.1](features/INV-invoice-scanning.md#51-acceptance-test-01--real-gemini-invoice-scan-15122026) |
| `f7-rg01-gemini-extraction-run1.txt`, `f7-tc-ai-offline-*.txt`, `f7-regression-2026-12-15.txt` | [INV §5.2](features/INV-invoice-scanning.md#52-inv-acceptance-test-campaign-15122026) |

## Official PRDs

The official PRDs (Hebrew, `.docx`) are kept by the team outside this
repository and are the source of truth. Current versions:

| PRD | Version | Feature ID | Based on main PRD |
|---|---|---|---|
| `CarCare_PRD_V1.2.docx` (main PRD) | 1.2, 22/12/2026 | – | – |
| `CarCare_PRD_MyGarage_v1.1.docx` | 1.1, 22/12/2026 | GAR | V1.2 |
| `CarCare_PRD_MaintenanceLog_v1.0.docx` | 1.0, 13/12/2026 | MNT | V1.1 |
| `CarCare_PRD_Expenses_v1.1.docx` | 1.1, 22/12/2026 | EXP | V1.2 |
| `CarCare_PRD_FuelLog_v1.1.docx` | 1.1, 22/12/2026 | FUEL | V1.2 |
| `CarCare_PRD_ServiceReminders_v1.0.docx` | 1.0, 13/12/2026 | REM | V1.1 |
| `CarCare_PRD_InvoiceScan_v1.0.docx` | 1.0, 13/12/2026 | INV | V1.1 |
| `CarCare_PRD_AIAssistant_v1.0.docx` | 1.0, 13/12/2026 | AI | V1.1 |
| `CarCare_PRD_GarageFinder_v1.0.docx` | 1.0 | GRF | V1.3 |
| `CarCare_PRD_FindMyCar_v1.0.docx` | 1.0, 27/12/2026 | FMC | V1.3 |
| `CarCare_PRD_FuelStationFinder_v1.0.docx` | 1.0, 27/12/2026 | FSF | V1.3 |

Account requirements (FR-001 – FR-005) exist only in the main PRD.

## Tests

Run on 22/12/2026 on Windows with Flutter 3.47.9, Node 24.15.0, Firebase CLI
15.38.1 and Java 21, from the repository root. Static analysis, unit and
widget, Firestore rules and the device test `records_flow_test.dart` were run
again on 23/12/2026 for the refuel time (D-11); the other suites were not, as
that change does not touch them.

| Suite | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | No issues |
| Unit and widget | `flutter test` | 1,097 passed (23/12/2026) |
| Firestore rules | `firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated --only firestore "flutter test test_emulator"` | 99 passed (23/12/2026) |
| Edge Function | `node --test "supabase/functions/carcare-files/tests/*.test.ts"` | 85 passed |
| File service contract | see below | 8 passed |
| Device integration | see below | 16 passed on a Pixel 8 Android emulator with local Firebase emulators: vehicles 5, records 4, invoice scanning 1, sign-in 6 (22/12/2026); records 4 passed again on 23/12/2026 |
| Real Gemini (opt-in) | [INV §5](features/INV-invoice-scanning.md#5-tests) | **Not run** (last run 15/12/2026) |

File service contract (Bash; the first command keeps running in its own
terminal):

```bash
node supabase/functions/carcare-files/tests/local_server.ts 54329 > server.json
CARCARE_CONTRACT="$(head -1 server.json)" flutter test test_contract
```

Device integration. Run one flow file at a time: `auth_flow_test.dart`,
`vehicles_flow_test.dart`, `records_flow_test.dart` or
`invoice_scan_flow_test.dart`. They use local emulators only, **replace an
installed copy of the app and uninstall it afterwards**:

```bash
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/vehicles_flow_test.dart -d <android-emulator-id>"
```

Do not pass the whole `integration_test` folder: it also contains the opt-in
`gemini_*_test.dart` files, which contact the real Firebase project and use its
Gemini quota.

The numbers above are the only current ones. Counts inside a feature document
belong to the date shown next to them.

## Maintaining these documents

- Use only the official feature IDs and requirement IDs (`GAR-FR-07`,
  `FR-008`); never renumber them.
- Keep the section structure of the feature documents.
- Cite the PRD version and the requirement ID.
- Give a test result only with its date, and only after running it.
- Record a difference between a PRD and the code in
  [prd-status.md](prd-status.md); do not resolve it silently.
- Do not edit historical documents or evidence.

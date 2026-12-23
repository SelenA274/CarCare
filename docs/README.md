# CarCare documentation

Index of the project documentation. Last full review against the PRDs and the
code: **22/12/2026** (commit `5715760` with the My Garage v1.1 changes of the
same day).

**Status legend**, used in every document:

| Status | Meaning |
|---|---|
| ✅ Implemented | In the code and covered by automated tests |
| 🟡 Partial | Part of the requirement is missing, or an acceptance check is still open |
| ⏳ Not implemented | Required by the current PRD; no code exists |

"Implemented" does not mean measured on a real device. Open measurements are
listed in [prd-status.md §6](prd-status.md#6-open-verification).

## Features

The official feature IDs are the requirement prefixes used in the PRDs. The
PRDs do not use "F" numbers.

| ID | Feature | Current PRD | Responsible | Status | Documentation |
|---|---|---|---|---|---|
| GAR | My Garage – Vehicle Management | v1.1 (22/12/2026) | Selen Amasha | ✅ | [f1-my-garage.md](f1-my-garage.md) |
| MNT | Maintenance Log | v1.0 (13/12/2026) | Selen Amasha | ✅ | [records-maintenance-fuel-expenses.md §3](records-maintenance-fuel-expenses.md#3-maintenance-log-mnt) |
| FUEL | Fuel & Charging Log | v1.1 (22/12/2026) | Selen Amasha | ✅ | [records-maintenance-fuel-expenses.md §4](records-maintenance-fuel-expenses.md#4-fuel--charging-log-fuel) |
| EXP | Expenses & Monthly Summary | v1.1 (22/12/2026) | Selen Amasha | ✅ | [records-maintenance-fuel-expenses.md §5](records-maintenance-fuel-expenses.md#5-expenses--monthly-summary-exp) |
| REM | Service Reminders | v1.0 (13/12/2026) | Lana Safadi | ✅ | [f6-service-reminders.md](f6-service-reminders.md) |
| INV | Invoice Scanning | v1.0 (13/12/2026) | Lana Safadi | 🟡 INV-AC-09 (real printed invoices) not met | [f7-invoice-scanning.md](f7-invoice-scanning.md) |
| AI | AI Assistant & History Analysis | v1.0 (13/12/2026) | Lana Safadi | 🟡 Real answers not evaluated (AI-NFR-05) | [f8-ai-assistant.md](f8-ai-assistant.md) |

The responsibilities follow the root `README.md`, which is authoritative for
them (decided 22/12/2026). The PRD title pages show a different division. For
everything else the current PRDs are authoritative.

### Old feature numbers

Older documents, code comments and file names use two different "F" numbering
schemes. Use the IDs above in new text.

| ID | In file names and implementation notes | In `sprint01/` drafts |
|---|---|---|
| GAR | F1 | F1 |
| MNT | F2 | F2 |
| FUEL | no fixed number | – |
| EXP | no fixed number | – |
| REM | F6 (F3 in some early notes) | **F3** |
| INV | F7 | – |
| AI | F8 | – |

## Shared documents

| Document | Content |
|---|---|
| [prd-status.md](prd-status.md) | Status of every main-PRD requirement, PRD ↔ code discrepancies, open decisions and open verification |
| [architecture.md](architecture.md) | Layers, screens and navigation, data model, saving rules, files, AI |
| [account-and-settings.md](account-and-settings.md) | Registration, sign-in, password reset, settings, account deletion |
| [environments.md](environments.md) | The single environment, running the app, emulators, configuration, safety checks |

## Historical documents

Kept as submission evidence. They describe the project at their date and are
**not** updated; each one starts with a note that points to the current document.

| Document | Date | Content |
|---|---|---|
| [phase1.md](phase1.md) | 12/12/2026 | Milestone 1: setup and authentication |
| [sprint01/README.md](sprint01/README.md) | 13/12/2026 | Sprint 01 review, feature selection and plan |
| [PRD-F1-my-garage.md](sprint01/PRD-F1-my-garage.md), [PRD-F2-maintenance-log.md](sprint01/PRD-F2-maintenance-log.md), [PRD-F3-service-reminders.md](sprint01/PRD-F3-service-reminders.md) | 13/12/2026 | Planning drafts, superseded by the official PRDs |
| [evidence/](evidence/) | 12–15/12/2026 | Screenshots and test output, listed below |

| Evidence | Used by |
|---|---|
| `d4-hosted-reset-invalid-link.jpg` | [phase1.md §5](phase1.md) |
| `scr01-android-he.png` | [phase1.md §8](phase1.md) |
| `f7-test01-1-…` to `f7-test01-8-….png`, `f7-test01-logcat-*.txt` | [f7-invoice-scanning.md §5.1](f7-invoice-scanning.md) |
| `f7-rg01-gemini-extraction-run1.txt`, `f7-tc-ai-offline-*.txt`, `f7-regression-2026-12-15.txt` | [f7-invoice-scanning.md §5.2](f7-invoice-scanning.md) |

## Official PRDs

The official PRDs (Hebrew, `.docx`) are kept by the team outside this
repository. Current versions:

- `CarCare_PRD_V1.2.docx` (main PRD, 22/12/2026)
- `CarCare_PRD_MyGarage_v1.1.docx`, `CarCare_PRD_FuelLog_v1.1.docx`,
  `CarCare_PRD_Expenses_v1.1.docx` (22/12/2026)
- `CarCare_PRD_MaintenanceLog_v1.0.docx`,
  `CarCare_PRD_ServiceReminders_v1.0.docx`,
  `CarCare_PRD_InvoiceScan_v1.0.docx`, `CarCare_PRD_AIAssistant_v1.0.docx`
  (13/12/2026)

## Tests

Run on 22/12/2026 on Windows with Flutter 3.47.9, Node 24.15.0, Firebase CLI
15.38.1 and Java 21, from the repository root:

| Suite | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | No issues |
| Unit and widget | `flutter test` | 1,093 passed |
| Firestore rules | `firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated --only firestore "flutter test test_emulator"` | 99 passed |
| Edge Function | `node --test "supabase/functions/carcare-files/tests/*.test.ts"` | 85 passed |
| File service contract | see below | 8 passed |
| Device integration | see below | 16 passed on a Pixel 8 Android emulator with local Firebase emulators: vehicles 5, records 4, invoice scanning 1, sign-in 6 |
| Real Gemini (opt-in) | [f7-invoice-scanning.md §5](f7-invoice-scanning.md#5-tests) | **Not run** (last run 15/12/2026) |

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

- Cite the PRD version and the requirement ID (`GAR-FR-07`, `FR-008`).
- Give a test result only with its date, and only after running it.
- Record a difference between a PRD and the code in
  [prd-status.md](prd-status.md); do not resolve it silently.
- Do not edit historical documents or evidence.

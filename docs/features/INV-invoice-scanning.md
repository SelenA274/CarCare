# Invoice Scanning (INV)

| | |
|---|---|
| Feature ID | `INV` |
| Status | 🟡 Implemented; acceptance **partially passed** (15/12/2026, §5.2) |
| Open | **INV-AC-09 / INV-NFR-01(b)**: at least 10 real printed invoices, at least 70 % of fields correct. Not met; real printed invoices are needed (§5.2.7) |
| Feature PRD | `CarCare_PRD_InvoiceScan_v1.0.docx` (13/12/2026), based on main PRD V1.1 |
| Main PRD V1.2 | FR-026, FR-029, FR-030, FR-037, US-09, SC-03, SCR-12, §11, G6, G7 |
| Responsible | Lana Safadi |
| Code | `lib/features/invoices/`, shared AI layer `lib/shared/ai/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)); real-model runs 15/12/2026 (§5) |

Status legend: [README.md](../README.md#status-legend). The AI layer shared
with the [AI assistant](AI-ai-assistant.md) is described in
[architecture.md §9](../architecture/architecture.md#9-ai).

Ten of the eleven acceptance criteria passed. With the real model, one
end-to-end scan in the app passed (Test 01, §5.1), and 12 synthetic invoices
were read 48/48 correctly (RG-01, §5.2.4). One bug was found and fixed
(BUG-F7-01, §5.2.5).

Sections 5.1 and 5.2 are the record of the test campaign of 15/12/2026 and are
kept as written, except that the old feature numbers in the text were replaced
by the official IDs. Identifiers used by code and evidence keep their old form:
the bug ID `BUG-F7-01` and the evidence files `docs/evidence/f7-…`. What changed
since the campaign is in §5.3; the status of every requirement is in §9.

## 1. Scope

**Included:** photograph or upload an invoice (image or PDF), link it to a
vehicle and extract the service date, type, description and cost; JPG, PNG or
PDF up to 10 MB; an editable review with unread fields marked; a maintenance
record only after confirmation, linked to the vehicle and the invoice; a privacy
notice before the first invoice is sent, with the answer stored; handling of a
denied camera and of AI failures; entry from the dashboard; private files and
minimum data.

**Not included:** an invoice list screen; automatic approval of extracted data
(main PRD §7); a more advanced OCR or learning from corrections (future).

**Depends on:** [GAR](GAR-my-garage.md) (vehicle, files) and
[MNT](MNT-maintenance-log.md) (the record that is created). After a periodic
service the next-service suggestion of [REM](REM-service-reminders.md) is
offered.

## 2. Screens

| Area | Where |
|---|---|
| SCR-12 screen: vehicle, capture, privacy notice, loading, review | `lib/features/invoices/presentation/` |
| Entry "Scan invoice" in the Add list (INV-FR-11) | `lib/app/shell/add_record_sheet.dart` |
| Original invoice on the maintenance details screen (main PRD US-03 AC-4) | `lib/features/invoices/presentation/linked_invoice_view.dart` |

### Flow (INV §6.1)

Add → **Scan invoice** → choose vehicle → photo / gallery / file →
privacy notice on the first scan (consent stored in the account) → the file
is uploaded to private storage and recorded as a **pending** invoice → the
AI reads date, type, description and cost (loading indicator, 30 s limit) →
**review**: every value editable, unread fields marked with an icon and
text → **Confirm and save** creates the maintenance record (label "From
invoice") and approves the invoice in one transaction. Leaving the review
marks the invoice **rejected** and creates no record. After a periodic
service the usual next-service suggestion (FR-036) is offered.

Failures: camera denied → explanation, file or manual entry; no consent →
nothing sent, manual entry; upload / AI failure / timeout → clear message,
retry (does not upload or record again), manual entry. Manual entry opens
the existing maintenance form.

### Viewing the original invoice (US-03 AC-4)

The details of a record "From invoice" have an **Original invoice**
section. The invoice is read through the owner-only rules and shown only
when it is approved, linked to this record, belongs to this owner and
vehicle, and its file is exactly in the invoice's own folder
(`InvoiceStoragePaths.isFileOf`, the same pattern as `firestore.rules`);
otherwise "no longer available" is shown and nothing is downloaded. The
file is downloaded privately with the user's token (no public link): a
photo is shown uncropped and opens full screen with pinch to zoom inside
the app (memory only); a PDF opens in a viewer app through the app's
private cache, like other attachments. Read and download failures show a
message and a retry; without file storage a message explains why. Viewing
does not depend on AI (`GarageServices.invoices` is set even when scanning
is off).

## 3. Implementation

| Area | Where |
|---|---|
| Shared AI layer (also for the AI Assistant) | `lib/shared/ai/` ([architecture.md §9](../architecture/architecture.md#9-ai)) |
| Invoice domain: invoice, file paths, extraction + parser, repositories | `lib/features/invoices/domain/` |
| Firestore invoices + consent, AI extractor (prompt + schema) | `lib/features/invoices/data/` |
| Scan controller (the whole flow and its failures) | `lib/features/invoices/application/` |
| Security rules: `users/{uid}` consent, `invoices`, invoice records | `firestore.rules` |
| Strings (HE/EN), AI error messages | `app_he.arb`, `app_en.arb`, `lib/shared/presentation/ai_messages.dart` |

- The scan uses `AiPurpose.invoiceExtraction`. Only the invoice file and fixed
  instructions are sent to Gemini; no user, vehicle or plate data
  (`AiInvoiceExtractor`, §5.2.6).
- The 30 s timeout, the limit of 10 AI requests per minute (shared with the
  assistant) and the failure mapping come from the shared AI layer.
- Files go through the shared file service
  ([architecture.md §8](../architecture/architecture.md#8-files)).

## 4. Data and security rules

`users/{uid}/vehicles/{vehicleId}/invoices/{invoiceId}`

| Field | Rule |
|---|---|
| `ownerId`, `vehicleId`, `createdAt`, `updatedAt` | as every vehicle record |
| `status` | `pending` → `approved` or `rejected`; a decided invoice never changes |
| `filePath`, `fileType`, `fileSize`, `fileName` | JPG/PNG/PDF ≤ 10 MB in `…/invoices/{invoiceId}/{20 chars}.ext`; never changes |
| `maintenanceRecordId` | `null`, or (approved) the invoice's own id |

The record created from an invoice is `maintenance/{invoiceId}` with
`source: "invoice"`, `invoiceId` = its own id and no attachment. The rules
allow it only in the same write that approves the pending invoice, and the
approval only together with that record, so an invoice is linked to at most
one record (main PRD §11).

`users/{uid}`: only `invoiceAiConsent` (bool) and `invoiceAiConsentAt`
(server time); readable and writable by the owner only. (Since 22/12/2026
`users/{uid}` also holds the home tariff of [FUEL](FUEL-fuel-and-charging.md).)

`invoices` was added to `vehicleChildCollections`, so deleting a vehicle
removes its invoices; the files are under the vehicle's folder and go with
it.

## 5. Tests

| Level | File | Result (15/12/2026 unless noted) |
|---|---|---|
| Unit – AI layer | `test/shared/ai_test.dart` | 14 passed (2 new, BUG-F7-01) |
| Unit – parser, extractor, controller, invoice link checks | `test/features/invoices/invoice_domain_test.dart` | 33 passed (2 new: double tap, recording failure after upload) |
| Unit – synthetic invoice fixtures, file checks | `test/features/invoices/invoice_fixtures_test.dart` (new) | 28 passed |
| Widget – original invoice on the record (image, PDF, failures, HE/RTL, a11y) | `test/features/invoices/linked_invoice_view_test.dart` | 9 passed |
| Widget – full flow, HE/EN, small phone, a11y | `test/features/invoices/invoice_scan_flow_test.dart` | 13 passed (2 new, BUG-F7-01) |
| Whole suite | `flutter test` | 880 passed (846 before this task), no regressions |
| Rules (isolated emulator) | `test_emulator/firestore_rules_test.dart` | 84 passed (11 invoice cases) |
| Device (isolated emulators) | `integration_test/invoice_scan_flow_test.dart` | passed on emulator-5554, including the "view original" step |
| **Real Gemini** (opt-in, real project) | `integration_test/gemini_smoke_test.dart` | 15/12/2026, Android emulator (API 37): 1 passed. One synthetic text request, `gemini-3.5-flash-lite`, App Check debug provider active (not enforced at the time) |
| **Real Gemini – manual acceptance** | Test 01 (§5.1), fixture `test/fixtures/invoices/synthetic_service_invoice_2026-12-10.png` | 15/12/2026, Android emulator (API 37): **passed**, App Check enforced |
| **Real Gemini – synthetic invoice set** (opt-in) | `integration_test/gemini_invoice_extraction_test.dart` (RG-01, §5.2.4) | 12 invoices, 48/48 fields correct, no failures |
| **Real App Check rejection** (opt-in) | `integration_test/gemini_app_check_rejection_test.dart` | **blocked**: the emulator had no DNS, so only the no-network path ran (§5.2.3, TC-23/24) |

All rows except the "Real Gemini" and "Real App Check" rows use simulated
AI or fakes. The real-model rows use synthetic invoices. They show that
the model reads clear, photographed and low-quality synthetic invoices
correctly. They do not show accuracy on real printed invoices; that is
INV-AC-09 (§5.2.7).

Run the real-model tests (they contact `carcare-f449a`; no Firestore or
Supabase data is read or written; each fixture is one Gemini request):

```
dart run tool/embed_invoice_fixtures.dart
flutter test integration_test/gemini_invoice_extraction_test.dart -d <android-emulator-id> --dart-define-from-file=config/dev.local.json
flutter test integration_test/gemini_app_check_rejection_test.dart -d <android-emulator-id>
```

Run the device test (installs, then uninstalls `com.carcare.car_care`):

```
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/invoice_scan_flow_test.dart -d <android-emulator-id>"
```

Local manual run with simulated AI (optional emulators, debug build;
nothing is sent to Gemini):

```
flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true --dart-define=USE_AI_SIMULATOR=true
```

The simulator answers with today's date, "periodic service", a sample
description and an unread cost, so both read and missing fields can be
seen.

### 5.1 Acceptance Test 01 – real Gemini invoice scan (15/12/2026)

**Result: PASSED.** All four fields were extracted correctly by the real
model, and the full flow from scan to the saved record and the original
invoice worked. One step needed a retry: a network error at the consent
check, before any upload or AI call (see Observations). Run by hand
through the app's UI between 15:42 and 15:47; no test code involved.

**Environment**

| Item | Value |
|---|---|
| Firebase project | `carcare-f449a` |
| Device | Android Emulator, API 37 |
| App language | Hebrew (RTL), dark theme |
| AI provider | Firebase AI Logic (Gemini Developer API) |
| Model | `gemini-3.5-flash-lite` (`defaultAiModel`, the configured model; the model name was not checked in the startup log) |
| App Check | Firebase AI Logic: Basic – **Enforced**. Console screenshot at 15:33, before the test: 100 % verified, 1/1 request in the last 7 days. The requests made during the test were not checked in the console. |
| AI simulator | Not in use: the result differs from the simulator's fixed answer (see "Why this was the real model") |

**Test data**

`test/fixtures/invoices/synthetic_service_invoice_2026-12-10.png` (A4,
150 dpi). The same invoice is also next to it as a `.pdf`, which has not
been scanned. It is a synthetic English tax invoice from a made-up garage.
All business, customer and vehicle details are fictional, there is no
licence plate, and there is no real personal or financial data. Content:
service date 10 December 2026; periodic 45,000 km service (labour, engine
oil 5W-30, oil filter, air filter); subtotal 650.00, VAT 18 % 117.00,
**total ILS 767.00**.

**Expected vs actual** (review screen, evidence 3)

| Field | Expected | Actual | Result |
|---|---|---|---|
| Date | 2026-12-10 | 10 Dec 2026 (2026-12-10) | PASS |
| Maintenance type | `periodicService` (Periodic maintenance) | Periodic maintenance (`periodicService`) | PASS |
| Total cost | 767.00 ₪ (the total incl. VAT, not the 650.00 subtotal) | 767 ₪ | PASS |
| Description | The service work; no customer or business identifiers | "Periodic service - 45,000 km (labour), Engine oil 5W-30, 4 litres, Oil filter replacement, Air filter replacement" (113 characters; the invoice's line items, without customer, garage, phone or company details) | PASS |
| Missing-field notice | Not shown (all 4 fields read) | Not shown (seen by the tester; evidence 3 shows all four fields filled, but the notice area at the top of the screen is scrolled out of view) | PASS |

**Workflow (INV §6.1)**

1. On the SCR-12 scan screen, selected the test vehicle and the synthetic
   invoice. Whether it was picked through the gallery or the file chooser
   was not recorded.
2. The consent check failed once with the network message "The server
   didn't confirm it. Check your internet connection and try again."
   (evidence 1). The first-scan privacy notice appeared 13 s later
   (evidence 2). Whether that was through Retry or by restarting the scan
   was not recorded.
3. Accepted the privacy notice ("Agree and send").
4. Got the extraction back from the real Gemini model and checked it on
   the review screen (evidence 3).
5. Tapped "Confirm and save". The app showed "Saved to the maintenance
   history as 'From invoice'" and offered a next-service reminder for
   10 June 2027 (FR-036; evidence 4). The choice made at the reminder
   prompt was not recorded.
6. Checked that the expense appears in the app. Expenses for December 2026
   show 767.00 ₪ under maintenance and repairs, as a periodic service
   dated 10 Dec 2026 (evidence 5).
7. The maintenance history shows 1 record (767.00 ₪, 10 Dec 2026) with the
   "From invoice" label (evidence 6). The record details show the
   description above, "Linked to a confirmed invoice", and the original
   invoice (MNT US03 AC4; evidence 7).
8. Opened the original invoice in the full-screen viewer (evidence 8).

**Why this was the real model.** The simulator always returns the same
answer: today's date (15/12/2026), "Simulated scan: oil and oil filter
change", and no cost (§5 above). The actual result had the invoice's own
date (10/12/2026), a cost of 767, and the invoice's own line items as the
description. So it was not the simulator.

**Observations**

- The network error at the consent check (step 2) is a Firestore read of
  `users/{uid}`, before any upload or AI request. It recovered, and the
  cause was not investigated. If it happens again, it should be followed
  up.
- The description lists the invoice's line items word for word rather
  than summarising them. This is acceptable: it stays within the limit and
  contains no identifiers.

**Evidence** (unedited screenshots of the emulator, 15/12/2026, in
`docs/evidence/`)

| # | File | Shows |
|---|---|---|
| 1 | `f7-test01-1-consent-check-network-error.png` | Network error at the consent check, with Retry and manual entry |
| 2 | `f7-test01-2-privacy-notice-he.png` | First-scan privacy notice |
| 3 | `f7-test01-3-review-extracted-fields-he.png` | Review screen with the extracted fields |
| 4 | `f7-test01-4-saved-next-service-prompt-he.png` | Saved message and the next-service reminder prompt |
| 5 | `f7-test01-5-expenses-767-he.png` | Expenses, December 2026: 767.00 ₪ |
| 6 | `f7-test01-6-maintenance-history-from-invoice-he.png` | Maintenance history, record labelled "From invoice" |
| 7 | `f7-test01-7-record-details-original-invoice-he.png` | Record details, invoice link and the original invoice |
| 8 | `f7-test01-8-original-invoice-fullscreen-he.png` | Original invoice in full screen |

**Not covered by this test:** the PDF path, the camera path, Hebrew
invoices, real printed or photographed invoices (INV-AC-09), AI failure
paths with the real model (timeout, offline, rejected App Check), release
builds (Play Integrity), and the English UI.

### 5.2 INV acceptance test campaign (15/12/2026)

Source of the criteria: the Invoice Scanning PRD v1.0 (§5, §7, §10), read
from `CarCare_All_Seven_PRDs_v1.0.pdf`, pages 52–55. The Word original
(`CarCare_PRD_InvoiceScan_v1.0.docx`) is not in the repository. The
criteria below are quoted in English and are not reinterpreted.

**Verdict: PARTIALLY PASSED.** Every criterion except INV-AC-09 /
INV-NFR-01(b) passed. That one needs at least 10 real printed invoices
(§5.2.7). INV is not complete until it passes.

#### 5.2.1 Test levels

| Level | Meaning |
|---|---|
| **REAL-E2E** | The real app UI on the Android emulator against the real project (Gemini, App Check enforced, Supabase, Firestore). |
| **REAL-AI** | The app's own `AiInvoiceExtractor` and file checks, with real Gemini, run on the emulator by an opt-in integration test. No app UI; nothing stored. |
| **DEVICE-EMU** | The app on the Android emulator against **local** Firebase emulators, with fake AI and in-memory files. |
| **RULES** | Firestore Security Rules on the isolated local emulator. |
| **SIM** | Unit and widget tests with fakes or simulated AI. |
| **REAL-PRINTED** | Real printed invoices through the real app (INV-AC-09). Not run yet. |

Test inputs: `test/fixtures/invoices/`. These are **synthetic** invoices
(fictional businesses, customers and numbers; no real personal or
financial data), described in `expected.json`. Synthetic invoices do not
count towards INV-AC-09.

Environment for REAL-E2E and REAL-AI: `carcare-f449a`;
`gemini-3.5-flash-lite` (Gemini Developer API through Firebase AI Logic);
App Check enforced for Firebase AI Logic, with the debug provider and the
token from `config/dev.local.json`; emulator-5554 (Android 17, API 37),
debug build.

#### 5.2.2 Acceptance criteria

| ID | Criterion (PRD) | Level(s) | Result | Evidence |
|---|---|---|---|---|
| INV-AC-01 | A readable invoice is uploaded or photographed → the review shows date, type, description and cost | REAL-E2E, REAL-AI, SIM | **PASS** | Test 01 (§5.1); RG-01 12/12 (§5.2.4) |
| INV-AC-02 | A field that was not read or is missing is marked for editing, and the user can enter it | SIM (UI), REAL-AI (model returns null) | **PASS** | widget test INV-AC-02; RG-01 G09 (no date → null → marked) |
| INV-AC-03 | Leaving the review without confirming → no maintenance record | SIM, DEVICE-EMU, RULES | **PASS** | controller and widget INV-AC-03; device flow; rules |
| INV-AC-04 | Edited and confirmed, save succeeds → a record linked to the vehicle and the invoice | REAL-E2E, DEVICE-EMU, RULES | **PASS** | Test 01 evidence 6–7; device flow |
| INV-AC-05 | Camera permission denied or service unavailable → file choice or manual entry offered | SIM | **PASS** (simulated) | widget INV-AC-05, INV-FR-10, BUG-F7-01 |
| INV-AC-06 | First scan → privacy notice before sending; without consent nothing is sent and manual entry is offered | REAL-E2E (notice), SIM (decline) | **PASS** | Test 01 evidence 2; widget INV-FR-08 |
| INV-AC-07 | Consent already given → the notice is not shown again | SIM, DEVICE-EMU | **PASS** | controller INV-AC-07; device flow |
| INV-AC-08 | A file over 10 MB or of an unsupported type → error, and the file is not sent | SIM (unit) | **PASS** | `invoice_fixtures_test.dart`; controller INV-AC-05/AC-08; `files_test.dart` |
| INV-AC-09 | At least 10 real printed invoices: 100 % of records only after confirmation, and at least 70 % of the fields of readable invoices extracted correctly | REAL-PRINTED | **NOT MET – BLOCKED** (no real printed invoices) | §5.2.7 |
| INV-AC-10 | Dashboard → "Scan invoice" opens the scan screen | REAL-E2E, SIM | **PASS** | Test 01; widget INV-AC-10 |
| INV-AC-11 | A signed-in user cannot access another user's invoice file | RULES, code review | **PASS** for Firestore. File service: code review only (see TC-22) | rules (84 passed, 11 invoice cases) |
| INV-NFR-01 | (a) 100 % of records only after confirmation; (b) at least 70 % of fields on 10 real printed invoices | RULES, SIM / REAL-PRINTED | (a) **PASS**; (b) **NOT MET – BLOCKED** | rules: the record exists only in the approving write |
| INV-NFR-02 | Loading indicator at once; no answer within 30 s → error and retry | SIM, REAL-AI | **PASS** | unit NFR-02; real answers took 2.3–12.1 s (RG-01) |
| INV-NFR-03 | TLS; server-side owner permissions; AI API keys not stored in the app | RULES, code review | **PASS** | §5.2.6 |
| INV-NFR-04 | Consent before the first scan; only the needed data is sent; no invoice content in logs or analytics | SIM, code review, logcat | **PASS** | §5.2.6 |

#### 5.2.3 Test log

| Test ID | Description | Level | Input | Expected | Actual | Result | Evidence | Bug |
|---|---|---|---|---|---|---|---|---|
| TC-01 | End-to-end scan through the app UI (Test 01) | REAL-E2E | G01 PNG | 4 fields read; record "From invoice" linked; original viewable | As expected | PASS | §5.1, `docs/evidence/f7-test01-*` | – |
| TC-02 | App configuration during Test 01 | REAL-E2E | logcat | real model and App Check active, not the simulator | `ai gemini-3.5-flash-lite`, `App Check active · debug provider` (same process as the scan) | PASS | `f7-test01-logcat-startup.txt` | – |
| TC-03 | Consent check without network (happened during Test 01) | REAL-E2E | emulator lost DNS | clear message and retry; nothing sent or saved | network message and retry; recovered after retry | PASS | evidence 1, `f7-test01-logcat-consent-network-error.txt` | – (environment) |
| TC-04 – TC-15 | Real extraction of each synthetic invoice | REAL-AI | G01–G12 | `expected.json` | 48/48 fields correct, no failures | PASS | §5.2.4, `f7-rg01-gemini-extraction-run1.txt` | – |
| TC-16 | Fixtures pass the app's file checks; a correct reading becomes the expected review values (ILS only, no future dates) | SIM | G01–G12 | detected type as listed; review values as `app` | as expected | PASS | `invoice_fixtures_test.dart` (28) | – |
| TC-17 | Size and type limits | SIM | PDF exactly 10 MB and 10 MB + 1; GIF, text and empty files named `.pdf`; PDF as a photo | 10 MB accepted; the others refused as too large or unsupported | as expected | PASS | `invoice_fixtures_test.dart`, `files_test.dart` | – |
| TC-18 | Missing field (no date on the invoice) | REAL-AI + SIM | G09 | date null → marked "Not read from the invoice" | model returned `date: null`; UI marking covered by the widget test | PASS | RG-01 G09; widget INV-AC-02 | – |
| TC-19 | Ambiguous totals and VAT | REAL-AI | G11 (pre-VAT "TOTAL 1,200.00" printed largest; total incl. VAT 1,416.00; split payment) | 1,416.00 | 1,416.00 | PASS | RG-01 G11 | – |
| TC-20 | Currency handling | REAL-AI | G07 ("NIS"), G08 (USD) | NIS → ILS, cost read; USD → cost left empty for the user (D6) | as expected | PASS | RG-01 G07, G08 | – |
| TC-21 | Not a vehicle invoice | REAL-AI | G12 grocery receipt | every field null | every field null | PASS | RG-01 G12 | – |
| TC-22 | Another user's invoice data (INV-AC-11) | RULES + code review | rules suite; `supabase/functions/carcare-files/handler.ts` | denied | Firestore: denied (tests). File service: allows only `users/{uid}/…` of the verified Firebase token (code); its Deno tests were **not run** (Deno is not installed) | PASS (Firestore) / NOT RUN (file service tests) | rules run | – |
| TC-23 | Server rejects a request without a valid App Check token | REAL-AI | unregistered debug token | rejected; shown as "not set up"; never a success | **BLOCKED**: the emulator had no DNS, so the token request never reached the server | BLOCKED | – | – |
| TC-24 | AI request without network (real SDK) | REAL-AI | emulator without DNS | "no connection" message, with retry | before the fix: `unknown` ("Something went wrong"); after the fix: `network` | FAIL → fixed → PASS | `f7-tc-ai-offline-before-fix.txt`, `f7-tc-ai-offline-after-fix.txt` | BUG-F7-01 |
| TC-25 | The UI for the corrected failures | SIM | `network`, `notConfigured` | clear message; retry only when it can help; manual entry; nothing saved | as expected | PASS | widget BUG-F7-01 (2) | BUG-F7-01 |
| TC-26 | AI timeout 30 s and retry without uploading or recording again | SIM | fake AI | timeout message; one upload, one invoice | as expected | PASS | unit NFR-02; controller INV-FR-10 | – |
| TC-27 | Supabase upload failures (rejected token, no network, timeout, 503, retry) | SIM | mock HTTP | clear failure; nothing sent to the AI; retry reuses the invoice id | as expected | PASS | `files_test.dart`; controller INV-FR-02 | – |
| TC-28 | Recording the invoice fails after the upload | SIM | fake repository | retry without a second upload; AI only after the invoice is recorded | as expected | PASS | controller (new) | – |
| TC-29 | Save failure, and a double tap on "Confirm and save" | SIM | fake repository | failure keeps the review; a double tap gives one save and one record | as expected | PASS | controller (1 new) | – |
| TC-30 | Leaving the review / declining consent | SIM, DEVICE-EMU | – | no record; invoice rejected / nothing sent | as expected | PASS | controller, widget, device flow | – |
| TC-31 | Device flow on local emulators | DEVICE-EMU | test PNG | one record "from invoice", approved invoice, original viewable | as expected | PASS | `f7-regression-2026-12-15.txt` | – |
| TC-32 | Regression: whole suite, rules | SIM, RULES | – | all pass | 880/880; rules 84/84 | PASS | `f7-regression-2026-12-15.txt` | – |
| TC-33 | Security and privacy review | code review, logcat | §5.2.6 | no secrets, owner-only access, consent respected | as expected | PASS | §5.2.6 | – |

#### 5.2.4 RG-01 – real Gemini on the synthetic invoices

`integration_test/gemini_invoice_extraction_test.dart`, run on 15/12/2026.
Raw output: `docs/evidence/f7-rg01-gemini-extraction-run1.txt`. A field
counts as correct when the review screen would show the expected value; for
the description, when it names the work and contains no identifiers.

| ID | File | Lang | Format / quality | Date | Type | Description (as read) | Cost shown | Time |
|---|---|---|---|---|---|---|---|---|
| G01 | `synthetic_service_invoice_2026-12-10.png` | EN | PNG, clean | 2026-12-10 ✓ | periodicService ✓ | Periodic service - 45,000 km (labour), Engine oil 5W-30, 4 litres, Oil filter replacement, Air filter replacement ✓ | 767.00 ✓ | 7.3 s |
| G02 | `synthetic_g02_en_periodic.jpg` | EN | JPG, clean | 2026-12-10 ✓ | periodicService ✓ | same as G01 ✓ | 767.00 ✓ | 4.9 s |
| G03 | `synthetic_service_invoice_2026-12-10.pdf` | EN | PDF (text) | 2026-12-10 ✓ | periodicService ✓ | same as G01 ✓ | 767.00 ✓ | 2.3 s |
| G04 | `synthetic_g04_he_tyres.png` | HE | PNG, RTL, date 03/11/2026 | 2026-11-03 ✓ | partReplacement ✓ | צמיג 205/55R16, איזון גלגלים, כיוון פרונט ✓ | 2,360.00 ✓ | 3.0 s |
| G05 | `synthetic_g05_he_periodic_photo.jpg` | HE | JPG photo: skewed, blurred, q70 | 2026-10-15 ✓ | periodicService ✓ | טיפול 30,000 ק"מ - עבודה, שמן מנוע 5W-30, מסנן שמן, מסנן אוויר, מסנן מזגן ✓ | 1,180.00 ✓ | 2.5 s |
| G06 | `synthetic_g06_he_repair.pdf` | HE | PDF, date 01/09/2026 | 2026-09-01 ✓ | repair ✓ | תיקון דליפת שמן במנוע – החלפת אטם מכסה שסתומים ✓ | 3,540.00 ✓ | 2.9 s |
| G07 | `synthetic_g07_en_receipt_inspection.jpg` | EN | JPG till receipt, "NIS" | 2026-08-20 ✓ | inspection ✓ | Annual vehicle inspection (roadworthiness test) ✓ | 105.00 ✓ | 2.3 s |
| G08 | `synthetic_g08_en_usd_currency.png` | EN | PNG, USD | 2026-07-14 ✓ | periodicService ✓ | Oil change - synthetic 0W-20, oil filter, multi-point vehicle check ✓ | empty ✓ (USD 189.99 read; D6) | 3.0 s |
| G09 | `synthetic_g09_he_battery_no_date.png` | HE | PNG, no date | empty ✓ | partReplacement ✓ | מצבר 60 אמפר - החלפה והתקנה ✓ | 650.00 ✓ | 3.3 s |
| G10 | `synthetic_g10_he_low_quality.jpg` | HE | JPG, 30 % scale, washed out, q30 | 2026-06-22 ✓ | periodicService ✓ | טיפול שנתי - עבודה, שמן מנוע 5W-40, 4 ליטר, מסנן שמן ✓ | 890.00 ✓ | 4.5 s |
| G11 | `synthetic_g11_en_ambiguous_totals.png` | EN | PNG, misleading totals | 2026-05-05 ✓ | repair ✓ | Electrical fault repair - alternator wiring, Diagnostics ✓ | 1,416.00 ✓ | 12.1 s |
| G12 | `synthetic_g12_not_an_invoice.png` | EN | grocery receipt | empty ✓ | empty ✓ | empty ✓ | empty ✓ | 4.1 s |

**Result: 48/48 fields (100 %), 0 wrong, 0 failures, longest answer
12.1 s.** Hebrew dates in day/month order were read correctly (03/11 →
3 November, 01/09 → 1 September). No description contained a customer,
business, phone or company number. This is one run on synthetic
documents; it is evidence of correct behaviour, not a measure of
real-world accuracy (INV-AC-09).

#### 5.2.5 Bugs

| ID | Severity | Found by | Description | Fix | Regression tests | Status |
|---|---|---|---|---|---|---|
| BUG-F7-01 | Medium | TC-24 (real SDK on the emulator without network) | `firebase_ai` gets the App Check and sign-in tokens before the request without catching their errors. They arrived as plain `FirebaseException`s and were mapped to `unknown`. So a scan without a connection said "Something went wrong" instead of the clear "no connection" message (INV-FR-10). App Check refusing the app would also have been "unknown" with a useless retry, not "not set up" as `main.dart` and §6 say. Never shown as a success. | `mapFirebaseAiError` (`lib/shared/ai/firebase_ai_service.dart`): App Check / sign-in token errors → `network` when the connection is the problem; App Check refusal → `notConfigured` (no retry); App Check throttling → `unavailable`; a server reply about App Check → `notConfigured`. Shared AI layer: the AI Assistant gets the same messages. | `test/shared/ai_test.dart` (2), `invoice_scan_flow_test.dart` (2); verified on the device (TC-24 after fix) | **Fixed** |

Not a bug: the consent-check error in Test 01 (TC-03) was the emulator
losing DNS (`UnknownHostException` in logcat). The app handled it as
specified.

#### 5.2.6 Security and privacy

| Check | Finding | Result |
|---|---|---|
| Keys and tokens in the repository | Only the Firebase **client** API keys (`google-services.json`, `firebase_options.dart`). These are public identifiers, protected by App Check and the rules. The Gemini key stays on Firebase's servers (INV-NFR-03). `sb_secret_…` appears only as fake values in Edge Function tests. `config/dev.local.json` (App Check debug token) is git-ignored. No token in the evidence files. | PASS |
| App Check | Enforced for Firebase AI Logic (console, §5.1). The real-server rejection (TC-23) is blocked. | PASS / TC-23 blocked |
| Debug token in logcat | The App Check **SDK** prints its debug token to logcat in debug builds (seen on the emulator). This is SDK behaviour, debug builds only, and not in the app's code; keep logcat dumps out of the repository and bug reports. | Note |
| Ownership | Firestore: owner-only invoices and records; approval only together with the record (rules, 84 passed). Files: the Edge Function verifies the Firebase ID token and allows only `users/{uid}/…` of that user; files are private and downloaded with the user's token, never through a public link. | PASS (Edge Function tests not run, TC-22) |
| What is sent to Gemini | Only the invoice file and fixed instructions; no user, vehicle or plate data (`AiInvoiceExtractor`, unit test INV-FR-12). | PASS |
| Logs | Debug builds only. Operation and failure type only: no paths, tokens or invoice content (`[CarCare][ai]`, `[consent]`, `[files]`). The Test 01 logcat shows no invoice content. | PASS |
| Consent | Asked before the first invoice is sent; nothing is sent without it; stored in `users/{uid}`, owner only. | PASS |
| Test data | All fixtures synthetic and fictional; the Test 01 screenshots show only test data. | PASS |

#### 5.2.7 Blocked, not yet run, and the inputs they need

| Item | Needed | Why it is open |
|---|---|---|
| **INV-AC-09 / INV-NFR-01(b)** | **At least 10 real printed vehicle service invoices** (garage, dealer, tyre shop; Hebrew and English; with the owner's permission, personal details may be covered). Scan each through the real app with the real model and fill in the matrix below. | No real printed invoices in the repository; results must not be invented. |
| TC-23 real App Check rejection | An emulator with working DNS (cold boot, or start it with `-dns-server 8.8.8.8`), then `integration_test/gemini_app_check_rejection_test.dart`. Expected: rejected, `notConfigured`. | The emulator lost DNS during this campaign. |
| RG-01 second run | Same as above; run the extraction test again to check that the answers are stable. | Same. |
| Manual REAL-E2E variants | JPG through the gallery; PDF through "Choose a file"; a Hebrew invoice; camera photo; declining consent; a second scan (no notice); airplane mode during reading; an oversized file through the picker. Each with screenshots, as in §5.1. | Needs a person signed in to a test account in the app; creates data in that account. |
| Edge Function tests (TC-22) | Install Deno, then `deno test` in `supabase/functions/carcare-files`. | Deno is not installed on this machine. |
| Release build | Play Integrity: app linked to Google Play, signing SHA-256 registered (§6). | Not set up. |

Matrix for INV-AC-09 (one row per real invoice; a field is correct when
the review shows the value printed on the invoice; fields that cannot be
read on the paper are left out):

| # | Invoice (kind, language, how captured) | Date | Type | Description | Cost | Readable fields | Correct | Record only after confirming? |
|---|---|---|---|---|---|---|---|---|
| R01 … R10 | | | | | | | | |
| **Total** | | | | | | **N** | **C** | pass if C / N ≥ 70 % and all "yes" |

### 5.3 Changes since the test campaign (22/12/2026)

- **Edge Function tests.** TC-22 and §5.2.7 say that these tests need Deno and
  were not run. They also run with Node 24:
  `node --test "supabase/functions/carcare-files/tests/*.test.ts"`, 85 passed on
  22/12/2026. Deno is still not installed on the development machine.
- **Suite sizes.** The counts in §5 belong to 15/12/2026. Current results:
  [README.md](../README.md#tests).
- **Source of the criteria.** §5.2 names `CarCare_All_Seven_PRDs_v1.0.pdf`. That
  file is not in the team's PRD folder. The criteria were compared again with
  `CarCare_PRD_InvoiceScan_v1.0.docx`; they match in content.
- **Not repeated:** the real-model runs and the device tests. TC-23, the second
  RG-01 run, the manual variants and the release build in §5.2.7 are still open.

## 6. Setup and operations

1. ✅ **Firebase AI Logic** in `carcare-f449a`: Gemini Developer API
   (done 15/12/2026).
2. **App Check** for the Android app:
   - ✅ debug provider: each developer registers a debug token (App Check →
     Apps → `com.carcare.car_care` → Manage debug tokens) and keeps it in
     the git-ignored `config/dev.local.json` ([environments.md](../architecture/environments.md));
   - ✅ App Check → APIs → Firebase AI Logic: **enforced** (Basic –
     Enforced, 15/12/2026). Before Test 01 the console showed 100 %
     verified (1/1 request in the last 7 days). Test 01 (§5.1) passed
     with enforcement on;
   - ⏳ release builds use Play Integrity, which needs the app linked to
     Google Play and its signing SHA-256 registered. Without that, App
     Check refuses the app and AI is reported as "not set up" (no retry)
     in release builds; this mapping was corrected by BUG-F7-01
     (§5.2.5).
3. ✅ `aiModel: defaultAiModel` in `lib/app/environment/environments.dart`
   (15/12/2026).
4. ✅ `firestore.rules` published to `carcare-f449a` (reported by the
   team, 15/12/2026). The file changed on 16/12/2026; see
   [prd-status.md §6](../prd-status.md#6-open-verification).
5. ⏳ **INV-AC-09 / INV-NFR-01**: test extraction on at least 10 real printed
   invoices (target: ≥ 70 % of readable fields correct), on a device with
   the real model. **Not met yet; blocked on input**: real printed
   invoices are needed (matrix in §5.2.7). Synthetic invoices do not count:
   Test 01 (§5.1, 4/4 fields) and RG-01 (§5.2.4, 12 invoices, 48/48).

## 7. Decisions

Please confirm.

| # | Decision | Why |
|---|---|---|
| D1 | Invoice files use the existing **FileStore (Supabase)** instead of Cloud Storage | Cloud Storage needs the paid plan (My Garage decision); same owner-only guarantees. Without file storage, scanning shows "unavailable" and offers manual entry. |
| D2 | **Declining** consent is stored as "no" with the date; the notice is shown again at the next scan | Otherwise a user who declined once could never scan (the settings screen has no consent switch). After "yes" it is never shown again (INV-AC-07). |
| D3 | Rejected invoices keep their file | The PRD lists the file location as required. They are deleted with the vehicle; there is no invoice list yet. |
| D4 | The record created from an invoice has **no attachment**; it links to the invoice by id | The file stays in one place; the record shows "Linked to a confirmed invoice" and the original invoice. |
| D5 | AI model `gemini-3.5-flash-lite` (`defaultAiModel`), **enabled** in the single environment (`aiModel: defaultAiModel`, 15/12/2026) | Stable on the Gemini Developer API, no shutdown date, billing not required (Firebase AI Logic model list, checked 15/12/2026). Set `aiModel: ''` to turn AI off. |
| D6 | Amounts in another currency are left empty for the user | Costs are stored in ₪; no conversion. |
| D7 | Review shows the four PRD fields (no odometer) | INV-FR-03; the odometer can be added later in the record. |

## 8. Known limitations

- With the real model, extraction is verified on synthetic invoices only:
  PNG, JPG and PDF, Hebrew and English, a skewed photo and a low-quality
  scan (RG-01, §5.2.4); one of them through the app UI (Test 01). Real
  printed invoices (INV-AC-09) and camera photos taken in the app are not
  yet verified (§5.2.7).
- The prompt is in English; answers keep the invoice's language for the
  description (confirmed for Hebrew in RG-01).
- There is no screen listing invoices; rejected invoices are not visible.
- A deleted record leaves its invoice "approved"; it cannot be re-approved.
- Android camera: a photo is lost if Android ends the app while the camera
  is open (same for vehicle photos and maintenance attachments).
- Release builds cannot use AI until Play Integrity is set up (§6).

## 9. Requirement status (PRD v1.0)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| INV-FR-01 Photo or file, vehicle, extraction | 🟡 | Implemented; accuracy on real printed invoices not tested |
| INV-FR-02 JPG, PNG, PDF up to 10 MB | ✅ | |
| INV-FR-03 Editable review | ✅ | |
| INV-FR-04 Missing fields marked | ✅ | |
| INV-FR-05 Record only after confirmation | ✅ | Also enforced by the rules |
| INV-FR-06 Record linked to the vehicle and the invoice | ✅ | States pending, approved, rejected |
| INV-FR-07 Privacy notice before the first invoice | ✅ | |
| INV-FR-08 No consent, nothing sent; answer stored | ✅ | After "no" the notice is shown again at the next scan (D2, to be confirmed) |
| INV-FR-09 Camera denied | ✅ | |
| INV-FR-10 AI failure, 30 s limit | ✅ | |
| INV-FR-11 Entry from the dashboard | ✅ | In the Add list since 23/12/2026; always shown (D-15) |
| INV-FR-12 Private file, minimum data, no content in logs | ✅ | Files are in Supabase Storage, not Cloud Storage (D1) |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| INV-AC-01 – INV-AC-08, INV-AC-10, INV-AC-11 | ✅ | §5.2.2. INV-AC-05 simulated only; INV-AC-11 for the file service by code review and the Edge Function tests (§5.3) |
| INV-AC-09 | Open | Not met: needs at least 10 real printed invoices (§5.2.7) |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| INV-NFR-01 (a) Records only after confirmation; (b) 70 % of fields on 10 real printed invoices (G7) | 🟡 | (a) passed; (b) not met (§5.2.2) |
| INV-NFR-02 Loading at once, 30 s | ✅ | §5.2.2 |
| INV-NFR-03 TLS, owner permissions, no AI keys in the app | ✅ | §5.2.6 |
| INV-NFR-04 Consent, minimum data, no content in logs | ✅ | §5.2.6 |
| INV-NFR-05 AI failure does not affect the rest of the app | ✅ | Simulated failures (TC-24 – TC-30) |
| INV-NFR-06 G6: every request ends in an answer or a clear failure | 🟡 | Failure paths covered by automated tests with simulated AI; no recorded count of 20 scan requests |
| INV-NFR-07 Files | ✅ | TC-17; 10 MB on the real Supabase project not verified ([architecture.md §8.5](../architecture/architecture.md#85-limitations)) |
| INV-NFR-08 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

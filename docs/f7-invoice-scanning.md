# F7 – Invoice Scanning (INV) and shared AI infrastructure

Status: **implemented and tested locally (emulators, simulated AI)**, 14/12/2026.
Not yet run against a real Gemini model: Firebase AI Logic and App Check
still need to be set up in a Firebase project (see §6).

Source: `docs/CarCare_PRD_InvoiceScan_v1.0.docx` (INV), master PRD v1.1
(FR-026, FR-029, FR-030, FR-037, US-09, SCR-12, §11).

## 1. What was built

| Area | Where |
|---|---|
| Shared AI layer (also for F8 AI Assistant) | `lib/shared/ai/` |
| Invoice domain: invoice, file paths, extraction + parser, repositories | `lib/features/invoices/domain/` |
| Firestore invoices + consent, AI extractor (prompt + schema) | `lib/features/invoices/data/` |
| Scan controller (the whole flow and its failures) | `lib/features/invoices/application/` |
| SCR-12 screen: vehicle, capture, privacy notice, loading, review | `lib/features/invoices/presentation/` |
| Dashboard entry "Scan invoice" (INV-FR-11) | `vehicle_records_overview.dart` |
| Original invoice on the maintenance details screen (MNT US03 AC4) | `invoices/presentation/linked_invoice_view.dart` |
| Security rules: `users/{uid}` consent, `invoices`, invoice records | `firestore.rules` |
| Strings (HE/EN), AI error messages | `app_he.arb`, `app_en.arb`, `shared/presentation/ai_messages.dart` |

### Flow (INV §6.1)

Dashboard → **Scan invoice** → choose vehicle → photo / gallery / file →
privacy notice on the first scan (consent stored in the account) → the file
is uploaded to private storage and recorded as a **pending** invoice → the
AI reads date, type, description and cost (loading indicator, 30 s limit) →
**review**: every value editable, unread fields marked with an icon and
text → **Confirm and save** creates the maintenance record (label "From
invoice") and approves the invoice in one transaction. Leaving the review
marks the invoice **rejected** and creates no record. After a periodic
service the usual next-service suggestion (FR-036) is offered.

### Viewing the original invoice (MNT US03 AC4)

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

Failures: camera denied → explanation, file or manual entry; no consent →
nothing sent, manual entry; upload / AI failure / timeout → clear message,
retry (does not upload or record again), manual entry. Manual entry opens
the existing maintenance form.

## 2. Shared AI infrastructure (for F8)

- `AiService` – provider-independent request (`AiRequest`: purpose, turns of
  text and file parts, system instruction, optional JSON schema,
  temperature, timeout) and failures (`AiFailure` / `AiException`).
- `FirebaseAiService` – Gemini through Firebase AI Logic (`firebase_ai`);
  the Gemini key never reaches the app. Maps SDK errors to `AiFailure`.
- `GuardedAiService` – wraps any service: 30 s timeout (NFR-02), at most
  10 requests per minute from the app (§14 "limit AI calls"), any
  unexpected error becomes an `AiException` (G6), debug logs contain the
  purpose and failure only (NFR-05).
- `SimulatedAiService` – local stand-in per `AiPurpose`, for emulator runs
  and tests. Nothing leaves the device.
- `AiMessages.aiFailureMessage` – localized messages for every failure.

F8 adds a responder for `AiPurpose.assistant` / `historyAnalysis` and its
own prompt; conversations stay in memory (AI-FR-09), so no storage or rules
are needed for them.

## 3. Data and rules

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
one record (master PRD §11).

`users/{uid}`: only `invoiceAiConsent` (bool) and `invoiceAiConsentAt`
(server time); readable and writable by the owner only.

`invoices` was added to `vehicleChildCollections`, so deleting a vehicle
removes its invoices; the files are under the vehicle's folder and go with
it.

## 4. Decisions (please confirm)

| # | Decision | Why |
|---|---|---|
| D1 | Invoice files use the existing **FileStore (Supabase)** instead of Cloud Storage | Cloud Storage needs the paid plan (F1 decision); same owner-only guarantees. Without file storage, scanning shows "unavailable" and offers manual entry. |
| D2 | **Declining** consent is stored as "no" with the date; the notice is shown again at the next scan | Otherwise a user who declined once could never scan (there is no settings screen yet). After "yes" it is never shown again (INV-AC-07). |
| D3 | Rejected invoices keep their file | The PRD lists the file location as required. They are deleted with the vehicle; there is no invoice list yet. |
| D4 | The record created from an invoice has **no attachment**; it links to the invoice by id | The file stays in one place; the record shows "Linked to a confirmed invoice" and the original invoice. |
| D5 | AI model `gemini-3.5-flash-lite` (`defaultAiModel`); **AI is off in the single environment** (`aiModel: ''`) until configured | `carcare-f449a` needs AI Logic, App Check and file storage first. |
| D6 | Amounts in another currency are left empty for the user | Costs are stored in ₪; no conversion. |
| D7 | Review shows the four PRD fields (no odometer) | INV-FR-03; the odometer can be added later in the record. |

## 5. Tests

| Level | File | Result (14/12/2026) |
|---|---|---|
| Unit – AI layer | `test/shared/ai_test.dart` | 12 passed |
| Unit – parser, extractor, controller, invoice link checks | `test/features/invoices/invoice_domain_test.dart` | 31 passed |
| Widget – original invoice on the record (image, PDF, failures, HE/RTL, a11y) | `test/features/invoices/linked_invoice_view_test.dart` | 9 passed |
| Widget – full flow, HE/EN, small phone, a11y | `test/features/invoices/invoice_scan_flow_test.dart` | 11 passed |
| Whole suite | `flutter test` | 681 passed, no regressions |
| Rules (isolated emulator) | `test_emulator/firestore_rules_test.dart` | 72 passed (11 new) |
| Device (isolated emulators) | `integration_test/invoice_scan_flow_test.dart` | scan flow passed 14/12/2026; the added "view original" step not yet run on a device |

Run the device test (installs, then uninstalls `com.carcare.car_care`):

```
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/invoice_scan_flow_test.dart -d <android-emulator-id>"
```

Local manual run (optional emulators, debug build; the simulator works even
while AI is disabled in the configuration):

```
flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true --dart-define=USE_AI_SIMULATOR=true
```

The simulator answers with today's date, "periodic service", a sample
description and an unread cost, so both read and missing fields can be
seen.

## 6. Setup still needed (needs your approval, console work)

1. **Firebase AI Logic** in `carcare-f449a`: console → AI Logic → Get
   started → Gemini Developer API (free tier).
2. **App Check** for the Android app: Play Integrity provider; for debug
   builds register the debug token printed in `adb logcat` (App Check →
   Apps → Manage debug tokens). Then enforce App Check for AI Logic.
3. Set `aiModel: defaultAiModel` in `lib/app/environment/environments.dart`
   (`docs/environments.md`); until then the real Gemini path is not offered.
4. Deploy the updated `firestore.rules` to `carcare-f449a` (with
   approval).
5. **INV-AC-09 / INV-NFR-01**: test extraction on at least 10 real printed
   invoices (target: ≥ 70 % of readable fields correct). Needs the real
   model; not done.

## 7. Known limitations

- Not verified against real Gemini, App Check or Supabase (see §6).
- The prompt is in English; answers keep the invoice's language for the
  description. Hebrew invoices are not yet measured (INV-AC-09).
- There is no screen listing invoices; rejected invoices are not visible.
- A deleted record leaves its invoice "approved"; it cannot be re-approved.
- Android camera: a photo is lost if Android ends the app while the camera
  is open (same as F1/F2).

# CarCare

**Smart vehicle management for car owners: a Flutter mobile app with Firebase, Supabase and Gemini AI.**

CarCare helps a car owner keep everything about their vehicles in one place:
vehicle details, maintenance history, refuels and fuel consumption, expenses,
and service reminders. It also has two AI features: scanning a garage invoice
into a maintenance record, and an assistant that answers car questions and
analyses a vehicle's maintenance history.

The app is bilingual. Hebrew is the default, displayed right to left, and
English is displayed left to right. It is built and tested on Android.

> Academic project: *Smart Mobile App Development with AI*, Kinneret Academic College.

---

## Table of contents

1. [Project overview](#1-project-overview)
2. [Key features and implementation status](#2-key-features-and-implementation-status)
3. [Technology stack](#3-technology-stack)
4. [System architecture](#4-system-architecture)
5. [Database and backend](#5-database-and-backend)
6. [Security](#6-security)
7. [AI integration](#7-ai-integration)
8. [Project structure](#8-project-structure)
9. [Installation and setup](#9-installation-and-setup)
10. [Testing and QA](#10-testing-and-qa)
11. [Known limitations](#11-known-limitations)
12. [Future improvements](#12-future-improvements)
13. [Team](#13-team)
14. [Further documentation](#14-further-documentation)

---

## 1. Project overview

| | |
|---|---|
| Platform | Flutter (Dart). Android is built and tested; iOS is configured but has not been built or tested |
| Languages | Hebrew (RTL, default and fallback) and English (LTR), switchable in the app |
| Authentication | Firebase Authentication (email and password) |
| Data | Cloud Firestore, owner-only security rules |
| Files (vehicle photos, attachments, invoices) | Supabase Storage (private bucket), reached only through a Supabase Edge Function |
| AI | Google Gemini through Firebase AI Logic, protected by Firebase App Check |
| Notifications | Local scheduled notifications on the device (no server push) |
| Environment | One shared Firebase project (`carcare-f449a`); local emulators and an AI simulator are available for development |

### Screenshots

The images below are unedited captures from an Android emulator. They are
stored in [`docs/evidence/`](docs/evidence/) as QA evidence, and every record
in them is synthetic test data.

| Sign in (Hebrew) | Invoice review after AI extraction | Maintenance history | Record linked to its invoice |
|---|---|---|---|
| <img src="docs/evidence/scr01-android-he.png" width="180" alt="Sign-in screen in Hebrew"> | <img src="docs/evidence/f7-test01-3-review-extracted-fields-he.png" width="180" alt="Invoice review screen with fields extracted by Gemini"> | <img src="docs/evidence/f7-test01-6-maintenance-history-from-invoice-he.png" width="180" alt="Maintenance history with a record created from an invoice"> | <img src="docs/evidence/f7-test01-7-record-details-original-invoice-he.png" width="180" alt="Maintenance record details showing the original invoice"> |

The sign-in capture was taken during Phase 1. The current visual design
(Design System V1, with light and dark themes) may differ in detail.

---

## 2. Key features and implementation status

Status legend:
- ✅ **Implemented**: present in the code and covered by automated tests.
- 🟡 **Partial**: implemented, but some verification or configuration is still open.
- ⏳ **Planned**: not implemented.

| Feature | Status | What the code does |
|---|---|---|
| **Authentication** | ✅ | Registration, sign-in and password reset by email. Sign-in errors are generic and never reveal whether an account exists. Network failures show a message instead of crashing. The session is restored when the app starts. |
| **Account settings (SCR-13)** | ✅ | Display name, language, notification permission status, and sign-out with confirmation. |
| **Account deletion (FR-005)** | 🟡 | The user re-enters their password, then the app deletes the user record, every vehicle with its records and files, the device's scheduled notifications, and finally the account. Success is reported only when every step completes. See [Known limitations](#11-known-limitations) for a security-rules gap that affects this flow. |
| **My Garage: vehicles (F1)** | ✅ | Add, edit, archive and permanently delete vehicles, with Active and Archive tabs. Archived vehicles are read-only and cannot be restored. Optional vehicle photo from the camera or gallery. Permanent deletion is a resumable, cascading process. |
| **Dashboard (SCR-02)** | ✅ | Vehicle selector, key facts, quick actions, this month's expenses, fuel consumption, upcoming reminders, and the AI assistant entry. Shows an empty state when there are no vehicles. |
| **Maintenance log** | ✅ | Add, edit and delete records. Types: periodic service, repair, inspection, part replacement and custom. Each record can have one JPG, PNG or PDF attachment of at most 10 MB. Records created from an invoice are labelled "From invoice". |
| **Fuel log** | ✅ | Refuel entries. Consumption is computed when read, from one full tank to the next, and is never stored. Odometer decreases are handled. Shows a trend. |
| **Expenses** | ✅ | Categories: fuel, maintenance, insurance, licensing, tyres and other. Monthly summary and date-range filter. Fuel and maintenance costs are read from their own collections, so no cost is counted twice. All amounts are in ILS. |
| **Service reminders (F6)** | ✅ | Insurance and licence reminders follow the vehicle's expiry dates. A next-service reminder is offered after a periodic service. Reminders can be turned off and on, completed, and show as overdue. Notifications fire at 09:00 local time on the day before and on the due date. Uses exact alarms when the user allows them, approximate alarms otherwise. |
| **Invoice scanning (F7)** | 🟡 | Photo, gallery or PDF → privacy consent on the first scan → upload to private storage → Gemini extracts the date, type, description and cost → the user reviews and confirms → a maintenance record is created, linked to the invoice. Ten of the eleven PRD acceptance criteria passed. **INV-AC-09** (accuracy on at least 10 real printed invoices) is not met yet, because no real invoices have been tested. |
| **AI assistant and history analysis (F8)** | 🟡 | Free-form car questions, optionally about one chosen vehicle, and an analysis of a vehicle's maintenance history and costs. The conversation is kept in memory only. Fully tested with simulated AI. With the real model, only one synthetic smoke request has been verified. |
| **Appearance** | ✅ | Light, dark and system theme, remembered between sessions. Bundled Heebo (Hebrew) and Inter (English) fonts. |
| **Release-build App Check (Play Integrity)** | ⏳ | Configured in code, but not set up in the console. Release builds therefore cannot use the AI features yet. |
| **Google or Apple sign-in** | ⏳ | Not implemented. |
| **List of scanned invoices** | ⏳ | Not implemented. Invoices are visible only through their linked maintenance record. |
| **iOS build** | ⏳ | Configured, never compiled or tested. |

---

## 3. Technology stack

| Layer | Technology | Notes |
|---|---|---|
| UI | Flutter (Dart SDK `^3.13.7`), Material 3 | Developed with Flutter 3.47 (stable). No router or state-management package |
| State | `ChangeNotifier` controllers | One controller per screen or flow |
| Localization | `flutter_localizations`, `intl`, gen-l10n (`lib/l10n/*.arb`) | Hebrew template, English translation |
| Authentication | `firebase_auth` | Email and password |
| Database | `cloud_firestore` | Offline persistence disabled on purpose (see §5) |
| AI | `firebase_ai` (Firebase AI Logic, Gemini Developer API) | Model `gemini-3.5-flash-lite` |
| App integrity | `firebase_app_check` | Debug provider in debug builds; Play Integrity (Android) or DeviceCheck (Apple) in release builds |
| File storage | Supabase Storage + Edge Function `carcare-files` (TypeScript, Deno) | Called from the app over HTTPS with `http` |
| Files on the device | `image_picker`, `file_picker`, `open_filex`, `path_provider` | |
| Notifications | `flutter_local_notifications`, `timezone`, `flutter_timezone` | Local scheduled notifications |
| Preferences | `shared_preferences` | Theme and language |
| Quality | `flutter_lints`, `flutter_test`, `integration_test` | Edge Function tests use Node's built-in test runner |

---

## 4. System architecture

### 4.1 High-level view

```mermaid
flowchart LR
  subgraph Device["Android device"]
    UI["Flutter UI<br/>(presentation)"] --> C["Controllers<br/>(application)"]
    C --> R["Repositories and services<br/>(domain interfaces)"]
    R --> FS["Firestore repositories"]
    R --> FILE["SupabaseFileStore"]
    R --> AI["GuardedAiService<br/>→ FirebaseAiService"]
    C --> N["LocalReminderNotifier"]
  end

  FS -->|"Firebase SDK<br/>+ ID token"| FST[("Cloud Firestore<br/>owner-only rules")]
  UI -.->|"sign in"| AUTH["Firebase Authentication"]
  FILE -->|"HTTPS<br/>Bearer Firebase ID token"| EF["Supabase Edge Function<br/>carcare-files"]
  EF -->|"service key<br/>(server side only)"| ST[("Supabase Storage<br/>private bucket")]
  EF --> Q[("Postgres<br/>per-user quota")]
  AI -->|"App Check token"| GEM["Firebase AI Logic<br/>→ Gemini"]
```

### 4.2 Layers inside each feature

Each feature under `lib/features/<feature>/` follows the same layout:

| Layer | Folder | Responsibility |
|---|---|---|
| Domain | `domain/` | Entities, validators and pure rules (for example `FuelConsumption`, `CostLedger`, `ReminderSchedule`), plus repository **interfaces** |
| Data | `data/` | Firestore, Supabase and AI implementations of those interfaces, and error mapping |
| Application | `application/` | `ChangeNotifier` controllers that coordinate a screen or flow (`GarageController`, `InvoiceScanController`, `AssistantController`, `AccountDeletionController`, …) |
| Presentation | `presentation/` | Screens, widgets and localized messages |

How the pieces are connected:
- `lib/main.dart` checks the environment, connects Firebase, and builds the concrete services.
- The services are bundled in `GarageServices` and passed down through `CarCareApp`, then `AuthGate`, then `DashboardScreen`.
- Tests swap the concrete services for in-memory fakes from `test/helpers/`.
- Navigation uses `Navigator` and `MaterialPageRoute`. `AuthGate` follows `authStateChanges()`: SCR-01 when signed out, the dashboard when signed in.

### 4.3 Cross-cutting rules

- **No false success.** Every Firestore write first reads the parent vehicle
  from the server, then runs in a transaction. It counts as done only after
  the server confirms it, within 15 seconds.
- **No duplicates on retry.** Document ids are generated once per form, so a
  retry or a double tap never creates a duplicate.
- **Fail-closed startup.** `environment_guard.dart` stops the app on a "CarCare
  can't start" screen, before connecting to anything, when:
  - the Firebase options belong to a different project;
  - an emulator, the AI simulator or the device file store is requested in a release build;
  - the file-service URL is not HTTPS.
- **Shared AI guard.** `GuardedAiService` wraps every AI call. It applies a
  30-second timeout and a limit of 10 requests per minute shared by all AI
  features, and turns any error into a typed `AiFailure`. Logs contain only
  the request purpose and the failure type.

---

## 5. Database and backend

### 5.1 Cloud Firestore layout

All user data is stored under the owner's uid. Records about a vehicle are
subcollections of that vehicle.

```
users/{uid}                                   invoiceAiConsent, invoiceAiConsentAt
└── vehicles/{vehicleId}                      make, model, year, licensePlate, odometerKm,
    │                                         fuelType, insuranceExpiry, licenseExpiry,
    │                                         imagePath, status, ownerId, createdAt, updatedAt
    ├── maintenance/{recordId}                type, date, odometerKm, description, costAgorot,
    │                                         source (manual | invoice), invoiceId, attachment*
    ├── fuel/{recordId}                       date, liters, amountAgorot, odometerKm, fullTank,
    │                                         odometerDecreaseConfirmed
    ├── expenses/{expenseId}                  amountAgorot, date, category, note, currency (ILS)
    ├── reminders/{insurance | license | nextService_{recordId}}
    │                                         type, dueDate, status, sourceType, sourceId,
    │                                         completedRecordId
    └── invoices/{invoiceId}                  status (pending | approved | rejected), filePath,
                                              fileType, fileSize, fileName, maintenanceRecordId
```

Conventions:
- **Money** is stored as an integer number of agorot (₪1 = 100 agorot).
- **Dates** are calendar strings in the form `YYYY-MM-DD`.
- **Timestamps** (`createdAt`, `updatedAt`) are always server time.
- **Vehicle status** goes `active → archived`, or `active | archived → deleted`. A vehicle can be removed only from `deleted`.
- **Invoice status** goes `pending → approved | rejected`. Once decided, an invoice never changes. An approved invoice and its maintenance record (with the same id) are written in one transaction.
- **Not stored:** fuel consumption, "overdue" reminder state, and AI conversations are all computed or kept in memory.
- **Offline persistence is disabled** (`persistenceEnabled: false`). Data is never shown as saved before the server confirms it, and no vehicle data stays on the device after sign-out.

### 5.2 File storage (Supabase)

```
App (SupabaseFileStore)
  ── HTTPS, Authorization: Bearer <Firebase ID token> ──▶
Edge Function carcare-files   (verifies token, path, size, type, quota)
  ── service key, server side only ──▶
Supabase Storage, private bucket carcare-files   (no client policies)
```

- **Path layout:**
  - `users/{uid}/vehicles/{vehicleId}/image/…` for vehicle photos;
  - `…/maintenance/{recordId}/…` for maintenance attachments;
  - `…/invoices/{invoiceId}/…` for invoices.
- **Endpoints:** `upload`, `download`, `delete` and `delete-folder`. Uploads never overwrite an existing file.
- **Allowed files:** JPG, PNG and PDF, detected from the file content, up to 10 MB each.
- **Quota:** at most 100 MB per user, enforced in Postgres (`supabase/file_quota.sql`). The functions lock the user's row, so concurrent uploads cannot exceed the limit together.
- **No links:** Firestore stores only storage paths. The app downloads files as bytes with the user's token, and never creates a public or signed URL.
- Firebase Cloud Storage is **not** used, because it requires the paid Blaze plan.

### 5.3 Deployment state

The repository does not record deployments, so the table only repeats what
the project documentation reports. The "Source" column says where each claim
comes from.

| Component | Reported state | Source |
|---|---|---|
| `firestore.rules` | Deployed to `carcare-f449a` on 2026-12-14. Later versions are "published (reported by the team)" | `docs/f1-my-garage.md` §4, `docs/f7-invoice-scanning.md` §6 |
| Supabase bucket and quota SQL | Applied | `docs/environments.md`, `docs/f1-my-garage.md` §5 |
| Edge Function `carcare-files` | Deployed. Vehicle-photo upload, display and replacement verified on an Android emulator | `docs/f1-my-garage.md` §5 |
| Firebase AI Logic (Gemini Developer API) | Enabled. App Check enforced for AI Logic on 2026-12-15 | `docs/environments.md` |

---

## 6. Security

| Area | Mechanism |
|---|---|
| **Data access** | `firestore.rules` allows each user to reach only `users/{their uid}/…`. There is no wildcard `{document=**}` allow, and every collection is validated field by field: allowed keys, types, ranges, text lengths, real calendar dates, server timestamps and permitted status changes. |
| **Archived vehicles** | The rules refuse new or changed records under an archived vehicle. Its records can be deleted only during permanent deletion. |
| **Consistency enforced on the server** | An invoice can be approved only in the same write that creates its maintenance record. A next-service reminder must point to an existing periodic service. Deleting that service, or changing its type, must also delete the reminder in the same write. |
| **File paths** | The rules and the Edge Function split paths into segments and compare them exactly. Document ids are never placed inside a regular expression. |
| **File service** | The Edge Function checks:<ul><li>the Firebase ID token: RS256 signature against Google's keys, plus `exp`, `iat`, `auth_time`, `aud`, `iss` and `sub`;</li><li>that the path belongs to the caller;</li><li>size (10 MB) and content type;</li><li>the user's quota.</li></ul>Unsigned tokens, such as those issued by the Auth Emulator, are always rejected. Errors and logs never contain paths, uids or tokens. |
| **Supabase database** | The quota tables have row-level security on and no policies. Privileges are revoked from `anon` and `authenticated`, so only the service role can use them. |
| **AI** | The Gemini API key stays on Firebase's servers and is never in the app. Firebase App Check is enforced for Firebase AI Logic. |
| **Secrets** | No server secrets are in the app or the repository. The Supabase service key exists only inside the Edge Function runtime. The App Check debug token is kept in the git-ignored `config/dev.local.json`. Firebase client configuration (`firebase_options.dart`, `google-services.json`) contains public identifiers, not secrets. |
| **Privacy** | Invoices are sent to the AI only after explicit consent, which is stored in `users/{uid}`. The assistant sends only the vehicle fields it needs: never the licence plate, ids, expense notes, photos or account data. Debug logs record operation and failure types only. |
| **Account deletion** | The password must be re-entered first. A wrong password deletes nothing. |

Testing behind these mechanisms:
- The Firestore rules are covered by an emulator test suite (84 tests, §10).
- The Edge Function's token, ownership, size, type and quota logic is covered by 84 Node tests that use test keys and in-memory storage.

These suites cover the logic, not the live deployment. Token **revocation**
is not checked by the Edge Function: a disabled account keeps file access
until its ID token expires, which takes at most one hour.

---

## 7. AI integration

Every AI call goes through one provider-independent layer in `lib/shared/ai/`:

| Class | Role |
|---|---|
| `AiService` / `AiRequest` | Describes a request: its purpose, text and file parts, a system instruction, an optional JSON schema, the temperature and the timeout |
| `FirebaseAiService` | Sends the request to Gemini through Firebase AI Logic, and maps SDK, App Check and token errors to `AiFailure` |
| `GuardedAiService` | Adds the 30-second timeout and the limit of 10 requests per minute, and makes sure no exception escapes untyped |
| `SimulatedAiService` | Answers locally for development and tests (`USE_AI_SIMULATOR=true`). Nothing leaves the device |

- **Model:** `gemini-3.5-flash-lite`, set in `lib/app/environment/environments.dart`.
- **Turning AI off:** set `aiModel: ''`. Invoice scanning and the assistant are then hidden, and the rest of the app keeps working.
- **Answer format:** the model is asked to answer in a strict JSON schema, and the app validates every answer before using it.

### Invoice scanning (F7)

- **What is sent:** only the invoice file and fixed instructions. No user, vehicle or licence-plate data is included.
- **What is extracted:** date, maintenance type, description and total cost. Fields the model could not read are marked for the user to fill in.
- **Currency:** amounts in a currency other than ILS are left empty, because the app does not convert currencies.
- **Confirmation:** nothing is saved until the user confirms the review screen. Leaving the review marks the invoice as rejected.

### AI assistant and history analysis (F8)

- **Vehicle context:** by default, no vehicle is chosen. The user can pick one active vehicle to give the assistant context.
- **Totals:** cost totals are calculated by the app and sent to the model. The model is told to quote them, never to calculate amounts itself.
- **Labels:** every answer shows "AI guidance · not a professional diagnosis" and states what it is based on. Questions about safety trigger a fixed notice to see a qualified mechanic.
- **Little or no data:** with no maintenance records, the history analysis makes no AI call. With fewer than three records, the result is marked as limited.
- **Memory:** the conversation exists only in memory, and the last three exchanges are sent as context. It is discarded when the screen closes and is never stored.

### Verification with the real model

| Check | Result | Reference |
|---|---|---|
| Smoke request (`gemini_smoke_test.dart`) | 1 synthetic request passed on an Android emulator, 2026-12-15 | `docs/f8-ai-assistant.md` §3 |
| End-to-end invoice scan through the app, with App Check enforced | Passed, 4 of 4 fields correct | `docs/f7-invoice-scanning.md` §5.1 |
| 12 **synthetic** invoices: Hebrew and English, PNG, JPG and PDF, low quality | 48 of 48 fields correct in one run | `docs/f7-invoice-scanning.md` §5.2.4 |
| Real printed invoices (INV-AC-09) | **Not run.** No real invoices were available | `docs/f7-invoice-scanning.md` §5.2.7 |
| Assistant and history analysis with the real model on a device | **Not run** | `docs/f8-ai-assistant.md` §4 |
| Real App Check rejection (TC-23) | **Blocked.** The emulator had no DNS | `docs/f7-invoice-scanning.md` §5.2.3 |

---

## 8. Project structure

```
.
├── lib/
│   ├── main.dart                 Startup: environment checks, Firebase, App Check, wiring of services
│   ├── firebase_options.dart     Firebase client configuration (generated by FlutterFire)
│   ├── app/
│   │   ├── app.dart, auth_gate.dart, theme.dart, theme_tokens.dart
│   │   ├── appearance/           Theme and language preferences and toggles
│   │   └── environment/          environments.dart (project id, Supabase URL, AI model), startup guard
│   ├── features/
│   │   ├── auth/                 Sign in, register, password reset, sign out
│   │   ├── account/              Account settings, account deletion
│   │   ├── dashboard/            SCR-02
│   │   ├── vehicles/             My Garage (F1)
│   │   ├── maintenance/          Maintenance log
│   │   ├── fuel/                 Fuel log and consumption
│   │   ├── expenses/             Expenses, cost ledger, records overview
│   │   ├── reminders/            Reminders, scheduling, local notifications
│   │   ├── invoices/             Invoice scanning (F7)
│   │   └── assistant/            AI assistant and history analysis (F8)
│   ├── shared/
│   │   ├── ai/                   AiService, FirebaseAiService, GuardedAiService, SimulatedAiService
│   │   ├── data/                 DataFailure, Firestore error mapping, VehicleRecordStore
│   │   ├── files/                FileStore, SupabaseFileStore, DeviceFileStore, attachment rules
│   │   ├── formatting/           Dates, decimals, text direction, text limits
│   │   ├── presentation/         Shared localized messages
│   │   └── widgets/              Buttons, cards, banners
│   └── l10n/                     app_he.arb, app_en.arb, generated localizations
├── supabase/
│   ├── functions/carcare-files/  Edge Function (TypeScript) and its Node tests
│   ├── storage_policies.sql      Private bucket definition
│   ├── file_quota.sql            Per-user quota tables and functions
│   └── config.toml               verify_jwt = false (the function verifies Firebase tokens itself)
├── test/                         Unit and widget tests, fakes in test/helpers/, invoice fixtures
├── test_emulator/                Firestore security-rules tests
├── test_contract/                Dart client against the real Edge Function handler (local server)
├── integration_test/             On-device tests, including opt-in real-Gemini tests
├── tool/embed_invoice_fixtures.dart
├── docs/                         Implementation notes, PRDs (sprint01/), QA evidence (evidence/)
├── firestore.rules
├── firebase.json                 Rules and Auth Emulator configuration
└── firebase.isolated.json        Isolated emulator instance for destructive tests
```

---

## 9. Installation and setup

### 9.1 Prerequisites

- Flutter SDK, stable channel, with a Dart SDK that satisfies `^3.13.7`.
- Android Studio or the Android SDK, and an Android emulator or device.
- Optional:
  - Firebase CLI and Java 11 or later, for the local emulators and the rules tests;
  - Node.js 24 or later, for the Edge Function tests;
  - Supabase CLI, only to redeploy the backend.

### 9.2 Install and run

```bash
git clone <repository-url>
cd CareCare
flutter pub get
flutter run
```

> ⚠️ A plain `flutter run` uses the **shared** Firebase project
> (`carcare-f449a`). Every account and record you create there is real.
> Use a test account with synthetic data only.

### 9.3 Development options (debug builds only)

```bash
# Local Firebase emulators (in a second terminal)
firebase emulators:start --only auth,firestore --project carcare-f449a

# App against the emulators, with simulated AI (nothing is sent to Gemini)
flutter run --dart-define=USE_AUTH_EMULATOR=true \
            --dart-define=USE_FIRESTORE_EMULATOR=true \
            --dart-define=USE_AI_SIMULATOR=true

# Developer-only settings from a git-ignored file
flutter run --dart-define-from-file=config/dev.local.json
```

| Switch | Effect |
|---|---|
| `USE_AUTH_EMULATOR`, `USE_FIRESTORE_EMULATOR` | Use the local emulators. The host defaults to `10.0.2.2`; the ports are 9099 and 8080 |
| `USE_AI_SIMULATOR` | Simulated AI answers |
| `USE_DEVICE_FILE_STORE` | Keep files in the app's private folder instead of Supabase. Needed with the emulators, because the file service accepts only real Firebase tokens |
| `APP_CHECK_DEBUG_TOKEN` | App Check debug token registered in the Firebase console. Keep it in `config/dev.local.json` and **never commit it** |
| `CARCARE_LOCALE=en` | Start in English |

A release build that sets any emulator or simulator switch refuses to start.
The same run configurations are in `.vscode/launch.json`.

### 9.4 Enabling the real AI features in a debug build

1. Run the app once. The App Check SDK prints a debug token to logcat
   (`adb logcat -s DebugAppCheckProvider`).
2. Register that token in the Firebase console: App Check → Apps → Manage
   debug tokens.
3. Save it as `APP_CHECK_DEBUG_TOKEN` in `config/dev.local.json`.

Without a registered token, AI requests are rejected and the app shows that
AI is not set up.

### 9.5 Backend setup (project owners only)

The Supabase bucket, quota SQL and Edge Function deployment steps are
documented in [`docs/f1-my-garage.md` §5](docs/f1-my-garage.md). The
security rules are deployed with
`firebase deploy --only firestore:rules --project carcare-f449a`, after
approval. The configuration values are explained in
[`docs/environments.md`](docs/environments.md).

---

## 10. Testing and QA

### 10.1 Test suites

| Suite | Location | How to run |
|---|---|---|
| Unit and widget tests: domain rules, controllers, screens, HE/EN and RTL, responsive layout (small and large phones, 2× text), accessibility | `test/` | `flutter test` |
| Static analysis | – | `flutter analyze` |
| Firestore security rules | `test_emulator/` | `firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated --only firestore "flutter test test_emulator"` |
| Edge Function | `supabase/functions/carcare-files/tests/` | `node --test "supabase/functions/carcare-files/tests/*.test.ts"` |
| Dart client against the Edge Function handler | `test_contract/` | Start `tests/local_server.ts`, then `flutter test test_contract` (see `docs/f1-my-garage.md` §6) |
| On-device flows: auth, vehicles, records, invoice scan | `integration_test/` | `firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test -d <device-id>"` |
| Real Gemini (opt-in; contacts the real project) | `integration_test/gemini_*_test.dart` | `flutter test integration_test/gemini_smoke_test.dart -d <device-id> --dart-define-from-file=config/dev.local.json` |

Destructive tests wipe the emulator's data. They therefore run on a
separate emulator instance (`firebase.isolated.json`, ports 9199 and 8180)
that stops by itself afterwards. Device tests install the app and then
uninstall it.

### 10.2 Latest local results

These suites were run locally on **2026-12-16** with Flutter 3.47.9 and
Node 24.15:

| Suite | Result |
|---|---|
| `flutter test` | **919 passed**, 0 failed |
| `flutter analyze` | **No issues** |
| Firestore rules (`test_emulator`, isolated emulator) | **84 passed** |
| Edge Function (`node --test`) | **84 passed**, 0 failed |

The following were **not** re-run for this README: the integration tests on
a device, the contract tests, and the real-Gemini tests. Their most recent
recorded results are in the feature documents, and they were last run on
2026-12-15. The Edge Function has not been tested under Deno: Deno is not
installed on the development machine.

### 10.3 Manual and acceptance QA (as recorded in `docs/`)

- **Notifications (F6):** 10 of 10 test notifications arrived within 1
  second of their scheduled time with exact alarms, on a Pixel 8 emulator
  (API 37) with the app closed. With approximate alarms, the delays were
  30 seconds to 4 minutes 30 seconds. See
  [`docs/f6-service-reminders.md`](docs/f6-service-reminders.md).
- **Invoice scanning (F7):** an end-to-end scan with the real model passed
  (with screenshots), as did 48 of 48 fields across 12 synthetic invoices.
  One bug, BUG-F7-01, was found and fixed. The overall verdict is
  **partially passed**, because of INV-AC-09. See
  [`docs/f7-invoice-scanning.md`](docs/f7-invoice-scanning.md).
- **Evidence** (screenshots, logcat extracts and test logs) is stored in
  [`docs/evidence/`](docs/evidence/).

---

## 11. Known limitations

**Security and data**
- **Account deletion and `users/{uid}`.** The deletion flow deletes the
  `users/{uid}` document, which stores the invoice AI consent. However,
  `firestore.rules` allows only `read`, `create` and `update` on that path,
  with no `delete`. With the rules as written, deleting an account whose user
  has answered the consent prompt is expected to stop with a permission
  error after the password check. No rules test covers this case.
- **Token revocation.** The Edge Function does not check revocation, so a
  disabled account keeps file access for up to one hour.
- **Orphan files.** Some files are left behind and count toward the user's
  quota until their vehicle is deleted:
  - a photo uploaded for a new vehicle whose form is then abandoned;
  - a replaced photo whose best-effort deletion failed;
  - an upload aborted after the server had already received it.

**AI**
- Invoice extraction has not been measured on real printed invoices
  (INV-AC-09 is open).
- The assistant and the history analysis have not been run against the
  real model on a device.
- The prompts are in English. The quality of Hebrew answers has not been
  measured.
- Release builds need Play Integrity, which is not set up. Until it is, AI
  reports "not set up" in release builds.
- The real App Check rejection test is blocked by emulator DNS.

**Not yet verified on Supabase**
- 10 MB uploads and downloads.
- Quota behaviour under truly concurrent uploads. The quota SQL was checked
  only on PGlite.
- The file-access smoke tests listed in `docs/f1-my-garage.md` §5.

**Product**
- There is no screen that lists scanned invoices, so rejected invoices are
  not visible.
- A record deleted after it was created from an invoice leaves that invoice
  approved.
- Archived vehicles cannot be restored.
- The dashboard's selected vehicle is not remembered after a restart.
- The app has no offline mode. Every save requires a connection.
- On Android, a photo is lost if the system ends the app while the camera
  is open.

**Platform**
- iOS has never been built or tested, and its permission texts are in
  English only.
- The password-reset web page hosted by Firebase is in English.
- The performance targets (for example GAR-NFR-01) have not been measured
  on real devices or networks.

---

## 12. Future improvements

These items come from the open points in the project documentation. None of
them is implemented.

- Allow the owner to delete `users/{uid}` in `firestore.rules`, and add a
  rules test and an integration test for full account deletion.
- Run the INV-AC-09 campaign on at least 10 real printed invoices.
- Run the assistant and history analysis against the real model, including
  the 20-question check (AI-NFR-05).
- Set up Play Integrity so that release builds can use the AI features.
- Finish the Supabase smoke tests: 10 MB files, the quota under concurrent
  uploads, and the 401 response without a token.
- Clean up orphan files automatically.
- Add an invoice list screen.
- Build and test on iOS.
- Add Google or Apple sign-in (PRD FR-034, Could).

---

## 13. Team

| Member | Responsibilities |
|---|---|
| Selen Amasha | Frontend and application development |
| Lana Safadi | Backend and database development |

**Course:** Smart Mobile App Development with AI, Kinneret Academic College.

---

## 14. Further documentation

| Document | Content |
|---|---|
| [docs/environments.md](docs/environments.md) | Environment, configuration, switches, test-data cleanup |
| [docs/phase1.md](docs/phase1.md) | Phase 1 (Milestone 1) implementation record |
| [docs/sprint01/](docs/sprint01/) | Sprint 01 plan and PRDs for F1 (My Garage), F2 (Maintenance Log) and F3 (Service Reminders) |
| [docs/f1-my-garage.md](docs/f1-my-garage.md) | Vehicles, the file service, the quota, the Supabase setup |
| [docs/records-maintenance-fuel-expenses.md](docs/records-maintenance-fuel-expenses.md) | Maintenance, fuel and expenses |
| [docs/f6-service-reminders.md](docs/f6-service-reminders.md) | Notification timing and test results |
| [docs/f7-invoice-scanning.md](docs/f7-invoice-scanning.md) | Invoice scanning, the shared AI layer, the acceptance campaign |
| [docs/f8-ai-assistant.md](docs/f8-ai-assistant.md) | AI assistant and history analysis |

The master PRD (v1.1) and the per-feature PRD Word documents are referenced
by these notes but are not stored in the repository.

---

*CarCare: making car management easier.*

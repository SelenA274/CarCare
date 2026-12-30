# CarCare 🚗

**Smart vehicle management for car owners, built with Flutter, Firebase, Supabase and Gemini.**

CarCare helps a car owner keep everything about their vehicles in one place:
vehicle details, maintenance history, fuel consumption, expenses, service
reminders, AI invoice scanning and an AI car-care assistant. The app works in
Hebrew (right to left, the default) and English (left to right).

> Academic project. *Smart Mobile App Development with AI*, Kinneret Academic College.

---

## Contents

- [Project overview](#project-overview)
- [Goals and main capabilities](#goals-and-main-capabilities)
- [Features and status](#features-and-status)
- [Architecture](#architecture)
- [Technology stack](#technology-stack)
- [Backend and integrations](#backend-and-integrations)
- [Security and data protection](#security-and-data-protection)
- [Localization and UI](#localization-and-ui)
- [Project structure](#project-structure)
- [Testing and quality assurance](#testing-and-quality-assurance)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [Team](#team)
- [Current status and known limitations](#current-status-and-known-limitations)
- [Future development](#future-development)

---

## Project overview

CarCare is an Android-first Flutter application. Every user signs in with an
email and password, and all their data is private to their account:

- **Cloud Firestore** stores structured data: vehicles and their records.
- **Supabase Storage** stores files: vehicle photos, maintenance attachments
  and invoice files. The app reaches it only through a Supabase Edge Function.
- **Gemini**, through Firebase AI Logic, reads invoices and answers car-care
  questions.

There is one shared environment, the Firebase project `carcare-f449a`. Local
Firebase emulators and an AI simulator are available for development. See
[docs/architecture/environments.md](docs/architecture/environments.md).

## Goals and main capabilities

| Goal | How CarCare addresses it |
|---|---|
| Keep vehicle information organized | A garage of vehicles with photos, odometer, vehicle type (petrol, diesel, hybrid, plug-in hybrid or electric) and insurance and licence expiry dates; vehicles can be archived or deleted |
| Track maintenance history | Maintenance records with attachments (JPG/PNG/PDF) and a suggested next service |
| Understand running costs | A fuel and charging log with fuel or electricity consumption, plus expenses with monthly summaries that count each cost once |
| Never miss a service or renewal | Date-based reminders for insurance, vehicle licence and the next service, with local notifications |
| Reduce manual data entry | AI invoice scanning: the user reviews every value before a record is created |
| Get guidance | An AI assistant that can take the vehicle's history into account, clearly labelled as guidance and not a professional diagnosis |

## Features and status

Legend: ✅ implemented · 🟡 implemented, with acceptance items still open · ⏳ planned (not implemented)

Each official feature has its own document under [docs/features/](docs/features/); the IDs are the requirement prefixes of the official PRDs. Overview and status legend: [docs/README.md](docs/README.md).

| Feature | Status | What exists | Documentation |
|---|---|---|---|
| Authentication | ✅ | Registration, sign-in, password reset and sign-out with email and password. Errors are mapped to clear, localized messages, and sign-in errors do not reveal whether an account exists | [docs/architecture/account-and-settings.md](docs/architecture/account-and-settings.md) |
| Account settings | ✅ | Email, display name, language, notification permission status, home electricity tariff, sign-out, and account deletion confirmed with the password (see [known limitations](#current-status-and-known-limitations)) | [docs/architecture/account-and-settings.md](docs/architecture/account-and-settings.md) |
| My Garage (GAR) | ✅ | Mandatory vehicle type, powertrain for hybrids and optional battery capacity; the type decides whether refuelling, charging or both are offered. Add, edit, archive (read-only, no restore) and permanently delete vehicles; Active and Archive tabs; vehicle photo from the camera or gallery; dashboard vehicle selection | [docs/features/GAR-my-garage.md](docs/features/GAR-my-garage.md) |
| Maintenance log (MNT) | ✅ | Maintenance records with an optional attachment, history, details and a next-service suggestion | [docs/features/MNT-maintenance-log.md](docs/features/MNT-maintenance-log.md) |
| Fuel & charging log (FUEL) | ✅ | By vehicle type: refuels with consumption from full tank to full tank; charges with date and time, cost by home tariff or amount paid, and kWh/100 km; one estimated energy cost per 100 km for a plug-in hybrid; trends | [docs/features/FUEL-fuel-and-charging.md](docs/features/FUEL-fuel-and-charging.md) |
| Expenses (EXP) | ✅ | Expenses in seven categories, a monthly summary and a date-range filter. Maintenance, fuel and charging costs are included without being copied, so each is counted once | [docs/features/EXP-expenses.md](docs/features/EXP-expenses.md) |
| Service reminders (REM) | ✅ | Date-based reminders (insurance, vehicle licence, next service) with upcoming, overdue, completed and off states; a dashboard card; local notifications at 09:00 the day before and on the due date, exact when Android allows it | [docs/features/REM-service-reminders.md](docs/features/REM-service-reminders.md) |
| Invoice scanning (INV) | 🟡 | Photo, gallery or PDF; a one-time privacy consent; Gemini extracts the date, type, description and cost; the user reviews and confirms; the maintenance record links to the original invoice. 10 of 11 acceptance criteria passed. Accuracy on **real printed invoices** (INV-AC-09) has not been tested yet | [docs/features/INV-invoice-scanning.md](docs/features/INV-invoice-scanning.md) |
| AI assistant (AI) | 🟡 | Questions with optional vehicle context, and analysis of a vehicle's history. Cost totals are calculated by the app, not by the model. Conversations are kept in memory only. The real model is verified by one synthetic request; real answers have not been evaluated yet | [docs/features/AI-ai-assistant.md](docs/features/AI-ai-assistant.md) |
| Garage Finder (GRF) | 🟡 | Authorised garages and vehicle test centres near the user or in a town, from bundled Ministry of Transport data; filter by repair type, call, and navigation with Waze or Google Maps. Device checks are open | [docs/features/GRF-garage-finder.md](docs/features/GRF-garage-finder.md) |
| Find My Car (FMC) | 🟡 | Sprint 02: "Parked here" on Home saves where the car is parked, with a note, an end time and a reminder on the device where it was set; a map with a legend, the distance and walking directions. Device checks on Android emulators done (18 of 19); approximate location and TalkBack swipe navigation not tested on a device; the account-deletion limitation (another signed-in device) is open for team review | [docs/features/FMC-find-my-car.md](docs/features/FMC-find-my-car.md) |
| Fuel Station Finder (FSF) | 🟡 | Fuel stations and public charging sites near the user or in a town, on a map and in a list, from bundled government data; filters by company and fast charging, and navigation with Waze or Google Maps. Some device checks are open | [docs/features/FSF-fuel-station-finder.md](docs/features/FSF-fuel-station-finder.md) |
| Design system | ✅ | Design tokens, Light, Dark and System theme (remembered), and the Heebo and Inter fonts bundled with the app | [docs/archive/sprint01/README.md](docs/archive/sprint01/README.md) (historical) |
| Google / Apple sign-in | ⏳ | Not implemented | |
| Invoice list screen | ⏳ | Not implemented; rejected invoices are not visible in the app | |

The official PRDs are kept by the team outside this repository and are the
source of truth ([docs/README.md](docs/README.md#official-prds)). The feature
documents linked above record what was actually built and verified, the status
of every requirement, and the differences from the PRDs
([docs/prd-status.md](docs/prd-status.md)). The drafts in
[docs/archive/sprint01/](docs/archive/sprint01/) are historical planning
documents, superseded by the official PRDs.

## Architecture

The app uses feature-first layering. Each feature has these folders:

- `domain/`: entities, repository interfaces and validation in pure Dart.
- `data/`: Firebase, Supabase and AI implementations.
- `application/`: `ChangeNotifier` controllers.
- `presentation/`: screens and widgets.

Repositories are created in [lib/main.dart](lib/main.dart) and injected through
`CarCareApp` → `AuthGate` → screens. Tests replace them with in-memory fakes,
so no mocking package is used. The app uses no state-management or routing
package: it uses `ChangeNotifier`, `ListenableBuilder` and `Navigator`.

```mermaid
flowchart LR
  subgraph App["Flutter app (Android)"]
    direction TB
    UI["presentation<br/>screens · widgets"]
    CTRL["application<br/>ChangeNotifier controllers"]
    DOM["domain<br/>entities · repository interfaces · validators"]
    DATA["data<br/>Firestore repositories"]
    FILES["shared/files<br/>SupabaseFileStore"]
    AI["shared/ai<br/>GuardedAiService → FirebaseAiService"]
    NOTIF["LocalReminderNotifier"]
    UI --> CTRL --> DOM
    DATA -. implements .-> DOM
    CTRL --> DATA
    CTRL --> FILES
    CTRL --> AI
    CTRL --> NOTIF
  end

  subgraph Firebase["Firebase project carcare-f449a"]
    AUTH["Firebase Authentication<br/>email / password"]
    FS[("Cloud Firestore<br/>owner-only rules")]
    FAL["Firebase AI Logic<br/>Gemini Developer API"]
    AC["App Check"]
  end

  subgraph Supabase["Supabase"]
    EF["Edge Function carcare-files<br/>verifies the Firebase ID token"]
    ST[("Storage<br/>private bucket carcare-files")]
    PG[("Postgres<br/>per-user file quota")]
  end

  ANDROID["Android local notifications"]

  CTRL --> AUTH
  DATA --> FS
  AI --> FAL
  AC -. protects .-> FAL
  FILES -- "HTTPS + Bearer Firebase ID token" --> EF
  EF --> ST
  EF --> PG
  NOTIF --> ANDROID
```

Main data layout in Firestore. Everything is under the owner's uid:

```
users/{uid}                                   invoice-AI consent, home electricity tariff
users/{uid}/vehicles/{vehicleId}
    ├── maintenance/{recordId}
    ├── fuel/{recordId}
    ├── charging/{recordId}
    ├── expenses/{expenseId}
    ├── reminders/{reminderId}
    └── invoices/{invoiceId}
```

## Technology stack

| Area | Technology |
|---|---|
| App | Flutter, Dart (SDK `^3.13.7`), Material 3 |
| Authentication | `firebase_auth` (email/password) |
| Database | `cloud_firestore` (offline persistence turned off on purpose) |
| AI | `firebase_ai` (Gemini `gemini-3.5-flash-lite`), `firebase_app_check` |
| Files | Supabase Storage through a Deno/TypeScript Edge Function; `http`, `image_picker`, `file_picker`, `open_filex`, `path_provider` |
| Notifications | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| Localization | `flutter_localizations`, `intl`, gen-l10n (ARB files) |
| Preferences | `shared_preferences` (theme and language) |
| Quality | `flutter_lints`, `flutter_test`, `integration_test`, Firebase Emulator Suite, Node test runner for the Edge Function |

## Backend and integrations

### Firebase (`carcare-f449a`)

- **Authentication**: email and password.
- **Cloud Firestore**: all structured data. Rules are in
  [firestore.rules](firestore.rules). They are tested against the emulator in
  [test_emulator/](test_emulator/).
- **Firebase AI Logic + App Check**: Gemini calls go through Firebase, so the
  Gemini API key never reaches the app. App Check is **enforced** for AI
  Logic. Debug builds use the debug provider and release builds use Play
  Integrity (release setup is still pending).
- **Firebase Cloud Storage is not used.** It requires the paid Blaze plan.

### Supabase (file storage)

Files are stored in **Supabase Storage**, in a private bucket with no client
access policies. The app never talks to the bucket directly: every upload,
download and delete goes through the
[`carcare-files` Edge Function](supabase/functions/carcare-files/). The function:

- verifies the user's **Firebase ID token** (RS256, issuer and audience);
- allows only paths under `users/{uid from token}/…`;
- accepts only JPG, PNG and PDF, detected from the content, up to 10 MB;
- enforces a **100 MB quota per user** with Postgres functions
  ([supabase/file_quota.sql](supabase/file_quota.sql)).

The bucket is set up by [supabase/storage_policies.sql](supabase/storage_policies.sql).
Files are downloaded as bytes with the user's token. No public or signed URL
is ever created.

### Gemini

All AI features use one shared layer in [lib/shared/ai/](lib/shared/ai/):

- a 30-second timeout;
- at most 10 requests per minute from the app;
- strict JSON response schemas;
- logs that contain no content.

A `SimulatedAiService` replaces Gemini for local runs and tests, so nothing
is sent. The AI features are hidden when the build has no AI model configured.

## Security and data protection

- **Owner-only data.** Firestore rules allow access only to
  `users/{uid}/…` of the signed-in user. They also validate every field and
  status transition, and allow new records only under an active vehicle.
- **No secrets in the app or the repository.** Only public client values are
  committed (Firebase options, the Supabase URL, the model name). They are all
  in [lib/app/environment/environments.dart](lib/app/environment/environments.dart).
  The Supabase service key exists only inside the Edge Function. App Check
  debug tokens are kept in the git-ignored `config/*.local.json`.
- **Fails closed.** The app shows a "CarCare can't start" screen and connects
  to nothing in these cases:
  - the Firebase configuration belongs to another project;
  - an emulator, the AI simulator or the device file store is requested in a
    release build;
  - the file service URL is not HTTPS.
- **No false success.** Every write is confirmed by the server first (15 s
  limit), and a retry never creates a duplicate.
- **Data minimisation for AI.**
  - Invoice scanning sends only the invoice file, and only after the user
    consents.
  - The assistant never sends the licence plate, ids, notes, photos or account
    data. Conversations are not stored.
- **Complete deletion.** Deleting a vehicle removes its Firestore records and
  its Supabase files. Deleting the account also removes every vehicle, the
  scheduled notifications and the account itself. Every step can be repeated
  safely after a failure.

## Localization and UI

- **Hebrew (RTL, default) and English (LTR)**, generated with gen-l10n from
  [lib/l10n/app_he.arb](lib/l10n/app_he.arb) (the template, so missing strings
  fall back to Hebrew) and [lib/l10n/app_en.arb](lib/l10n/app_en.arb).
- A **language switcher** on the sign-in screen and in My account. The
  choice is remembered across restarts.
- Inputs that are left to right by nature, such as email, amounts and plates,
  stay LTR in Hebrew. A text bubble follows the direction of its own text.
- **Light, Dark and System themes**, remembered across restarts. Heebo is used
  for Hebrew and Inter for English; both are bundled under the SIL OFL.
- Widget tests check the main screens on small and large phones, at 2× text
  size, in both languages, and against Flutter's accessibility guidelines.

## Project structure

```
lib/
  main.dart                 Startup: environment checks, Firebase, App Check, dependency wiring
  app/                      CarCareApp, AuthGate, theme and tokens, language and theme preferences
    shell/                  Bottom bar, Add list, Services (docs/architecture/navigation.md)
    environment/            Single environment definition and fail-closed startup checks
  features/
    auth/                   Sign-in, registration, password reset, sign-out
    account/                Account settings and account deletion
    dashboard/              Home screen
    vehicles/               My Garage (GAR)
    maintenance/            Maintenance log (MNT)
    fuel/                   Fuel and charging log (FUEL)
    expenses/               Expenses and monthly summary (EXP), dashboard record section
    reminders/              Service reminders and notifications (REM)
    invoices/               Invoice scanning (INV)
    assistant/              AI assistant (AI)
  shared/                   AI layer, file storage, data errors, formatting, shared widgets
  l10n/                     ARB files and generated localizations
supabase/                   Edge Function carcare-files, storage and quota SQL
test/                       Unit and widget tests (fakes, no Firebase needed)
test_emulator/              Firestore rules tests (Firestore Emulator)
test_contract/              Dart client against the real Edge Function handler
integration_test/           Device tests (emulators) and opt-in real-Gemini tests
tool/                       Embeds the synthetic invoice fixtures for device tests
docs/                       Feature documents, architecture, PRD status, archive and evidence
```

## Testing and quality assurance

| Level | Location | Needs |
|---|---|---|
| Unit and widget | [test/](test/) | Nothing; in-memory fakes |
| Firestore rules | [test_emulator/](test_emulator/) | Firebase CLI (isolated emulator instance) |
| Edge Function | [supabase/functions/carcare-files/tests/](supabase/functions/carcare-files/tests/) | Node 24+ |
| File service contract | [test_contract/](test_contract/) | Node (local function server) |
| Device integration | [integration_test/](integration_test/) | Android emulator and Firebase emulators |
| Real Gemini (opt-in) | `integration_test/gemini_*_test.dart` | A registered App Check debug token |

```bash
flutter analyze
flutter test

# Firestore rules. These tests delete emulator data, so they run on a
# separate instance that stops by itself (firebase.isolated.json).
firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated \
  --only firestore "flutter test test_emulator"

# Device integration tests. They install the app and uninstall it afterwards.
# Run one *_flow_test.dart file at a time: the integration_test folder also
# holds opt-in gemini_*_test.dart files that contact the real Gemini service.
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a \
  --only auth,firestore "flutter test integration_test/vehicles_flow_test.dart -d <android-emulator-id>"

# Edge Function
node --test "supabase/functions/carcare-files/tests/*.test.ts"
```

Latest local run (22/12/2026):

| Suite | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 1,093 passed |
| Firestore rules (`test_emulator`) | 99 passed |
| Edge Function (`node --test`) | 85 passed |
| File service contract (`test_contract`) | 8 passed |
| Device integration (the four `*_flow_test.dart` files) | 16 passed on an Android emulator with local Firebase emulators |

Earlier device and real-model results, with their dates, are recorded in the
feature documents, for example
[docs/features/INV-invoice-scanning.md §5](docs/features/INV-invoice-scanning.md#5-tests). No code-coverage
figure is recorded.

## Getting started

### Prerequisites

- Flutter SDK with a Dart version that satisfies `^3.13.7`
- Android Studio with an Android emulator (`minSdk` follows Flutter's default)
- Optional: Firebase CLI and Java 11+ (emulators), Node 24+ (Edge Function tests)

### Run

```bash
git clone https://github.com/SelenA274/CarCare.git
cd CarCare
flutter pub get
flutter test                 # no Firebase access needed
```

**Option A: local emulators and simulated AI (recommended for development).**
Nothing reaches the real project.

```bash
# Terminal 1
firebase emulators:start --only auth,firestore --project carcare-f449a

# Terminal 2 (debug build, Android emulator)
flutter run --dart-define=USE_AUTH_EMULATOR=true \
            --dart-define=USE_FIRESTORE_EMULATOR=true \
            --dart-define=USE_AI_SIMULATOR=true
```

The Edge Function accepts only real Firebase sign-in, so photos and
attachments do not upload with emulator accounts. To keep files on the device
instead, add `--dart-define=USE_DEVICE_FILE_STORE=true`.

**Option B: the shared environment.**

```bash
flutter run
```

> ⚠️ This connects to the real Firebase project, which the whole team shares.
> Use a test account with synthetic data only.

[.vscode/launch.json](.vscode/launch.json) contains the same configurations
for VS Code.

## Configuration

| Item | Where | Committed? |
|---|---|---|
| Firebase project id, Supabase URL, AI model | [lib/app/environment/environments.dart](lib/app/environment/environments.dart) | Yes (public client values) |
| Firebase client options | [lib/firebase_options.dart](lib/firebase_options.dart), `android/app/google-services.json` | Yes (public client values) |
| Firestore rules and emulators | [firestore.rules](firestore.rules), [firebase.json](firebase.json), [firebase.isolated.json](firebase.isolated.json) | Yes |
| Supabase function, bucket and quota | [supabase/](supabase/) | Yes (no keys) |
| App Check debug token and local switches | `config/dev.local.json` | **No** (git-ignored, per developer) |
| Supabase function secrets (`FIREBASE_PROJECT_ID`, service key) | Supabase project settings | **No** |

To use the real Gemini model in a debug build, register an App Check debug
token in the Firebase console. Put it in `config/dev.local.json`, then run:

```bash
flutter run --dart-define-from-file=config/dev.local.json
```

The file format, the available switches and the Supabase deployment steps are
described in
[docs/architecture/environments.md](docs/architecture/environments.md#supabase-file-storage-setup).

## Team

Each team member owns a set of features, defined by that feature's product
requirements document (PRD). The PRD files are kept outside this repository.
The feature documents linked below record what was built and verified. (The
PRD title pages show a different division; the division below was decided on
22/12/2026, see [docs/prd-status.md](docs/prd-status.md#4-conflicts-that-need-a-decision), C-01.)

### Selen Amasha (4 features)

| ID | Feature | PRD | Documentation |
|---|---|---|---|
| GAR | My Garage: vehicle management (המוסך שלי – ניהול כלי רכב) | `CarCare_PRD_MyGarage_v1.1.docx` | [docs/features/GAR-my-garage.md](docs/features/GAR-my-garage.md) |
| MNT | Maintenance log (יומן טיפולים ותחזוקה) | `CarCare_PRD_MaintenanceLog_v1.0.docx` | [docs/features/MNT-maintenance-log.md](docs/features/MNT-maintenance-log.md) |
| EXP | Expenses and monthly summary (הוצאות וסיכום חודשי) | `CarCare_PRD_Expenses_v1.1.docx` | [docs/features/EXP-expenses.md](docs/features/EXP-expenses.md) |
| FUEL | Fuel and charging log (יומן תדלוקים, טעינות וצריכה) | `CarCare_PRD_FuelLog_v1.1.docx` | [docs/features/FUEL-fuel-and-charging.md](docs/features/FUEL-fuel-and-charging.md) |

### Lana Safadi (4 features)

| ID | Feature | PRD | Documentation |
|---|---|---|---|
| REM | Service reminders and notifications (תזכורות שירות והתראות) | `CarCare_PRD_ServiceReminders_v1.0.docx` | [docs/features/REM-service-reminders.md](docs/features/REM-service-reminders.md) |
| INV | Invoice scanning (סריקת חשבונית) | `CarCare_PRD_InvoiceScan_v1.0.docx` | [docs/features/INV-invoice-scanning.md](docs/features/INV-invoice-scanning.md) |
| AI | AI assistant and history analysis (עוזר AI וניתוח היסטוריה) | `CarCare_PRD_AIAssistant_v1.0.docx` | [docs/features/AI-ai-assistant.md](docs/features/AI-ai-assistant.md) |
| FMC | Find My Car: where I parked (איפה החניתי – שמירת מיקום הרכב), Sprint 02 | `CarCare_PRD_FindMyCar_v1.0.docx` | [docs/features/FMC-find-my-car.md](docs/features/FMC-find-my-car.md) |
| FSF | Fuel Station Finder (דלק וטעינה) | `CarCare_PRD_FuelStationFinder_v1.0.docx` | [docs/features/FSF-fuel-station-finder.md](docs/features/FSF-fuel-station-finder.md) |

## Current status and known limitations

The core features listed above are implemented. The current limitations are:

- **Firestore rules.** The rules for the vehicle type, charging and the home
  tariff are not deployed yet; until they are, this version of the app cannot
  save vehicles, charges or the tariff.
- **Android only.** iOS is configured, but it has not been built or tested,
  because no macOS machine was available.
- **Release builds cannot use AI yet.** Play Integrity requires the app to be
  linked to Google Play and its signing key registered. Until then, App Check
  rejects release builds, and they report AI as "not set up".
- **Invoice scanning accuracy** has been verified only on synthetic invoices
  (12 invoices, 48 of 48 fields correct). The target of at least 70 % of
  fields correct on 10 or more real printed invoices has not been tested.
- **AI assistant quality** has not been evaluated: real-model answers,
  including the 20-question check and Hebrew answer quality, are still to be
  tested on a device.
- **Account deletion is not yet verified against the real project.** The
  end-to-end test in
  [integration_test/vehicles_flow_test.dart](integration_test/vehicles_flow_test.dart)
  passed on 22/12/2026 on an Android emulator with local Firebase emulators.
  Deleting the account's files on the real Supabase project was not tested.
- **File storage is partly unverified on real Supabase.** The local tests
  verify that deleting a vehicle removes every file under its folder,
  including nested maintenance and invoice files, and releases their quota.
  They use an in-memory storage, not Supabase. Not yet verified on Supabase:
  10 MB uploads, the quota under concurrent uploads, and cleanup after
  deleting a vehicle. Photo upload, display and replacement were verified on
  an emulator.
- **Some orphan files are still possible.** A vehicle photo that was uploaded
  but never saved is now deleted when the user leaves the form, removes the
  photo or picks another one. It is deleted only after a server read confirms
  that no vehicle points to it. Files can still be left behind in these cases:
  - the server cannot be reached for that check;
  - the save reached the server after the check (a rare timeout race);
  - a maintenance attachment is discarded in its form;
  - a replaced file could not be deleted.

  Files under an existing vehicle are removed when the vehicle is deleted.
  Until then they count toward the user's quota.
- **Token revocation is not checked** by the Edge Function. A disabled account
  keeps file access until its ID token expires, which takes at most one hour.
- **No offline mode, by design.** Saving requires a connection.
- The Firebase-hosted password-reset web page is shown in English only.

## Future development

- Play Integrity setup and a tested release build, then an iOS build.
- Real-invoice accuracy testing (INV-AC-09) and evaluation of the assistant's
  real answers.
- Running the device integration tests on a physical phone.
- An invoice list (including rejected invoices), and the same unsaved-upload
  cleanup for maintenance attachments.
- Google and Apple sign-in.
- Measuring the performance targets (load times, the 15 s save limit) on real
  devices and networks.

---

*CarCare: making car management easier.*

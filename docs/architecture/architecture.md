# Architecture

Current structure of the app and its backend, and the infrastructure that
several features share. Details of one feature are in its own document
([README.md](../README.md#features)).

Last checked: 23/12/2026 against commit `3125fcd` (documentation and code).

## 1. Overview

```
Flutter app (Android; iOS configured, not built)
  ├─ Firebase Authentication     email and password
  ├─ Cloud Firestore             all structured data, owner-only rules
  ├─ Firebase AI Logic           Gemini, protected by App Check
  ├─ Supabase Edge Function      carcare-files → private bucket + quota (Postgres)
  └─ Local notifications         reminders, scheduled on the device
```

There is one environment, `carcare-f449a` ([environments.md](environments.md)).

## 2. Code layout

```
lib/
  main.dart            connects the services and starts the app
  app/                 app widget, AuthGate, environment, theme, language
  features/<feature>/
    domain/            entities, validation, repository interfaces (pure Dart)
    data/              Firestore, AI and device implementations
    application/       controllers (ChangeNotifier)
    presentation/      screens and widgets
  shared/              AI layer, files, errors, formatting, common widgets
  l10n/                app_he.arb (template), app_en.arb, generated code
```

| Folder | Feature |
|---|---|
| `lib/features/vehicles` | [GAR](../features/GAR-my-garage.md) |
| `lib/features/maintenance` | [MNT](../features/MNT-maintenance-log.md) |
| `lib/features/fuel` | [FUEL](../features/FUEL-fuel-and-charging.md) |
| `lib/features/expenses` | [EXP](../features/EXP-expenses.md); also the dashboard record section and the shared record links |
| `lib/features/reminders` | [REM](../features/REM-service-reminders.md) |
| `lib/features/invoices` | [INV](../features/INV-invoice-scanning.md) |
| `lib/features/assistant` | [AI](../features/AI-ai-assistant.md) |
| `lib/features/garage_finder` | [GRF](../features/GRF-garage-finder.md) |
| `lib/features/station_finder` | [FSF](../features/FSF-fuel-station-finder.md) |
| `lib/features/auth`, `lib/features/account` | Sign-in, settings, account deletion ([account-and-settings.md](account-and-settings.md)) |
| `lib/features/dashboard` | SCR-02 (Home) |
| `lib/app/shell` | Bottom bar, Add list, Services ([navigation.md](navigation.md)) |

Not every feature has every layer (for example, `dashboard` has only
`presentation/`). There is no state-management or router package: controllers
are `ChangeNotifier`s, services are passed through constructors
(`GarageServices`), and tests replace them with fakes from `test/helpers/`.

Shared code:

```
lib/shared/data/        DataFailure, DataException, 15 s timeout, Firestore error
                        mapper, VehicleRecordStore
lib/shared/files/       AttachmentRules (JPG/PNG/PDF, 10 MB, type by content),
                        FileStore (interface), SupabaseFileStore (calls the
                        carcare-files Edge Function), AttachmentPicker
lib/shared/ai/          AiService, GuardedAiService, FirebaseAiService,
                        SimulatedAiService
lib/shared/location/    DeviceLocation (in use only), distance, towns, and
                        NearbyController (GRF and FSF)
lib/shared/links/       LinkOpener (dialer and web links to other apps)
lib/shared/presentation data_messages.dart, ai_messages.dart (localized failure texts)
supabase/functions/carcare-files/
                        firebase_token.ts (Firebase ID token verification),
                        handler.ts (actions, ownership, size and type checks),
                        index.ts (Deno entry, Supabase Storage adapter), tests/
```

## 3. Screens and navigation

`AuthGate` shows SCR-01 when signed out and `MainShell` when signed in: a
bottom bar with Home (SCR-02), My car, Add, Services and My account (SCR-13).
All other screens are pushed with `Navigator`. Contents, empty states and the
rules for new features are in [navigation.md](navigation.md).

| Screen | Name | Opened from | Feature |
|---|---|---|---|
| SCR-01 | Sign in / register / reset password | Start, signed out | Account |
| SCR-02 | Home (dashboard) | Start, signed in | GAR (with sections of the other features) |
| SCR-03 | Vehicle list (Active / Archive) | Vehicle name on Home and My car | GAR |
| SCR-04 | Vehicle form | Vehicle name, empty state, SCR-03, SCR-05 | GAR |
| SCR-05 | Vehicle details | My car, SCR-03 | GAR |
| SCR-06 | Maintenance history, form, details | My car, Add (form), SCR-05 | MNT |
| SCR-07 | Expenses | My car, Add (form), SCR-05 | EXP |
| SCR-08 | Fuel and charging log, refuel form, charging form | My car, SCR-02 (forms), SCR-05, SCR-07 | FUEL |
| SCR-09 | Reminders | My car, SCR-02 (one reminder), SCR-05, a notification | REM |
| SCR-10 | AI assistant | Services | AI |
| GRF-SCR-01, GRF-SCR-02 | Garage list, garage details | Services | GRF |
| FSF-SCR-01 | Fuel and charging: map and list | Services | FSF |
| SCR-12 | Invoice scanning | Add | INV |
| SCR-13 | Account settings | My account | Account (home tariff: FUEL) |

SCR-11 (comparison of models) was cancelled in main PRD V1.1.

## 4. Data model (Firestore)

```
users/{uid}                                    AI consent, home tariff
users/{uid}/vehicles/{vehicleId}               vehicle
  …/maintenance/{recordId}                     maintenance records
  …/fuel/{recordId}                            refuels
  …/charging/{recordId}                        charges
  …/expenses/{expenseId}                       expenses
  …/reminders/{insurance | license | nextService_{recordId}}
  …/invoices/{invoiceId}                       scanned invoices
users/{uid}/parking/current                    parking spot (FMC), one per account
```

Conventions:

- Dates are calendar dates, `YYYY-MM-DD`, without a time. A charge also has a
  local time, `HH:MM`, to order charges on one day.
- Money is a whole number of agorot (₪1 = 100). The home tariff is a whole
  number of 1/10,000 ₪ per kWh.
- Times of creation and update come from the server.
- The parking spot's end time is an instant (a timestamp), so the rules can
  compare it with the server's time.
- Consumption, energy cost, totals and "overdue" are calculated when read, never stored.
- The vehicle type (`fuelType`) decides whether refuelling and charging are
  offered and which figure is shown ([GAR §3.3](../features/GAR-my-garage.md#33-what-the-vehicle-type-decides)).

Field lists: vehicle in [GAR §4](../features/GAR-my-garage.md#4-data-and-security-rules),
maintenance in [MNT §4](../features/MNT-maintenance-log.md#4-data-and-security-rules),
refuels and charges in [FUEL §4](../features/FUEL-fuel-and-charging.md#4-data-and-security-rules),
expenses in [EXP §4](../features/EXP-expenses.md#4-data-and-security-rules),
reminders in [REM §4](../features/REM-service-reminders.md#4-data-and-security-rules),
invoices in [INV §4](../features/INV-invoice-scanning.md#4-data-and-security-rules),
parking spot in [FMC §4](../features/FMC-find-my-car.md#4-data-and-security-rules).

## 5. Security rules

`firestore.rules` allows a signed-in user to reach only `users/{uid}/…` of
their own account. It validates every field, allows new records only under an
active vehicle, keeps archived vehicles read-only, and denies every path that
is not listed (no broad `{document=**}` allow). The rules are tested in
`test_emulator/firestore_rules_test.dart`.

Rules shared by the records under a vehicle:

- File paths are split into segments and compared for equality; ids are never
  put into a regular expression.
- Only six collections exist under a vehicle (`maintenance`, `fuel`,
  `charging`, `expenses`, `reminders`, `invoices`); any other is denied.
- Records can be deleted while the vehicle is active or is being deleted, never
  while it is archived. Permanent deletion works in batches of 400 documents.
- Dates must be real calendar dates (1900–9999).
- Text limits are counted in UTF-16 code units (`TextLimit`); an emoji counts
  as 2 or more.

Feature-specific rules are in each feature document (§4). Deploying the rules
needs the team's approval:

```
firebase deploy --only firestore:rules --project carcare-f449a
```

Deployment state: [prd-status.md §6](../prd-status.md#6-open-verification).

## 6. Saving data

No offline mode and no false success:

- Firestore runs with `persistenceEnabled: false`.
- Every write first reads the document from the server, then runs in a transaction. It completes only after the server confirms it. Without a connection, the server read fails immediately and no write is started.
- What the Android emulator showed:
  - With a real connection loss (airplane mode), a transaction fails with `unavailable` and is not applied later.
  - With the SDK's `disableNetwork()`, a transaction is queued and applied on reconnect. The server read prevents this.
- An operation that does not finish within 15 s is shown as failed, with retry; the form keeps its values. 15 s is the PROPOSED target of NFR-11 (GAR-NFR-07), applied here as a client-side limit; it has not been measured on real networks.
- A new document's id is generated once per form. Every retry saves the same id, so a double tap or a retry after a timeout never creates a second document (NFR-09).

## 7. Records under a vehicle

### 7.1 Shared design (MNT, FUEL, EXP)

All records live under the vehicle, so ownership, archive and permanent
deletion work the same way as for the vehicle:

```
users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}
users/{uid}/vehicles/{vehicleId}/fuel/{recordId}
users/{uid}/vehicles/{vehicleId}/charging/{recordId}
users/{uid}/vehicles/{vehicleId}/expenses/{expenseId}
```

- Every record has `ownerId`, `vehicleId`, `createdAt` and `updatedAt`
  (server time). Dates are `YYYY-MM-DD`; money is a whole number of agorot
  (₪1 = 100).
- Writes go through `VehicleRecordStore` (`lib/shared/data/vehicle_record_store.dart`):
  a server read of the vehicle, then a transaction that checks that the vehicle
  exists and is active. A write succeeds only after the server confirms it
  (15 s limit). Ids are created once per form, so a retry never creates a
  duplicate.
- Records of an archived vehicle can be read but not added, changed or deleted.
- **Dashboard** (`lib/features/expenses/presentation/vehicle_records_overview.dart`):
  a one-tap refuel and/or charge (by vehicle type); this month's expenses; the
  latest consumption, or the energy cost of a plug-in hybrid. The same file has
  the links from My car and from the vehicle details screen.

### 7.2 Contract for features that use a vehicle

Every record feature (MNT, FUEL, EXP, REM, INV) follows these rules. A new one
must follow them too.

- **References:**
  - Reference a vehicle by `vehicleId` under `users/{uid}/vehicles/{vehicleId}`.
  - Read `status`. Archived vehicles are read-only, get no active reminders, and must not receive new records.
- **Storing data under a vehicle:**
  - Add the collection name to `vehicle_child_collections.dart`.
  - Add create and update rules that require the parent vehicle to be `active`.
  - Re-run the cascade-deletion tests.
- **Files:** use `FileStore`, `AttachmentRules` and `AttachmentPicker`, with paths under the vehicle folder.
- **Errors and timeouts:** use `DataFailure` / `DataException`, `serverConfirmationTimeout`, and `dataFailureMessage`.
- **Screens:** follow the rules in [navigation.md §3](navigation.md#3-rules-for-new-features); links to a vehicle's records go into `vehicleRecordLinks`, shared by My car and SCR-05 (GAR-AC-04).

## 8. Files

Vehicle photos, maintenance attachments and invoices are stored in the private
Supabase bucket `carcare-files`, below `users/{uid}/vehicles/{vehicleId}/`.
Firebase Cloud Storage is not used: it needs the paid Blaze plan (D-04 in
[prd-status.md](../prd-status.md#3-requirements-implemented-differently)). The
app reaches the bucket only through the `carcare-files` Edge Function, which
verifies the Firebase ID token itself (no Firebase Blaze, no Supabase
third-party auth). Setup: [environments.md](environments.md#supabase-file-storage-setup).

### 8.1 File access

```
App (SupabaseFileStore)
  -- HTTPS, Authorization: Bearer <Firebase ID token> -->
Edge Function carcare-files  (verifies the token, checks the path, size, type)
  -- service-role key, server side only -->
Supabase Storage, private bucket carcare-files (no client policies)
```

Actions (all need `Authorization: Bearer <Firebase ID token>`):

| Request | Result |
|---|---|
| `POST …/carcare-files/upload?path=…` with the file bytes | 201; never overwrites (409); full quota: 413 `quota_exceeded` |
| `GET …/carcare-files/download?path=…` | 200 with the bytes, `Cache-Control: no-store` |
| `POST …/carcare-files/delete` `{"path": …}` | 200, also when the file is already gone |
| `POST …/carcare-files/delete-folder` `{"folder": "users/{uid}/vehicles/{id}"}` | 200, also when empty (safe retry) |

Checks done by the function, on the server:
- **Token.** RS256 signature against Google's public keys for Firebase ID tokens, `exp`, `iat`, `auth_time`, `aud` = Firebase project id, `iss` = `https://securetoken.google.com/<project id>`, non-empty `sub`. Unsigned tokens (as the Firebase Auth Emulator issues) are always rejected. 401 for every missing, malformed (including invalid base64 and tokens over 8 KB) or invalid token; 503 only when Google's keys cannot be loaded. A request with an invalid token never reaches storage or the quota database (tested for every action).
- **Ownership.** The path must be `users/{uid from the token}/…` with only safe characters (no `..`, no empty segments) and end in `.jpg`, `.png` or `.pdf`. Folder deletion accepts only a whole vehicle folder of the caller. Anything else is 403.
- **Size.** At most 10 MB; larger bodies are rejected (413) without being buffered.
- **Type.** Detected from the content (JPG, PNG, PDF), and it must match the extension (415).
- **Quota.** At most 100 MB in total per Firebase user (`CARCARE_USER_QUOTA_BYTES`). See §8.4.
- **Privacy.** Errors and logs never contain paths, uids or tokens.

The app maps the answers to `DataFailure`: 401/403 → permission, 404 → not found, 413 `quota_exceeded` → storage full, other 413 → too large, 415 → unsupported type, 500/502/503/504 → file storage unavailable, no connection or timeout → network. A failed request is never reported as success.

### 8.2 Timeouts

| Operation | Limit | Why |
|---|---|---|
| Saving data (Firestore) | 15 s (`serverConfirmationTimeout`) | NFR-11 (PROPOSED target), unchanged |
| File upload or download | 120 s (`fileTransferTimeout`; set per environment in `SupabaseStorageConfig.transferTimeout`) | 10 MB needs about 84 s at 1 Mbit/s; 120 s allows about 0.75 Mbit/s and ends before Supabase's 150 s request limits |
| File deletion, vehicle folder deletion (function call) | 15 s | small requests; vehicle deletion as a whole keeps its 60 s limit |

When a limit is reached, the HTTP request is aborted (`AbortableRequest`), so an upload still being sent stops, and the operation fails with "network" and Retry. Saving a vehicle with a photo can therefore take up to 120 s + 15 s; the form shows progress and cannot be left while saving. There is no Cancel button.

### 8.3 Storage paths

| Owner | Path |
|---|---|
| Vehicle photo (GAR) | `users/{uid}/vehicles/{vehicleId}/image/{20 chars}.jpg\|png` |
| Maintenance attachment (MNT) | `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}/{random}.{ext}` |
| Invoice (INV) | `users/{uid}/vehicles/{vehicleId}/invoices/{invoiceId}/{20 chars}.{ext}` |

Deleting a vehicle deletes its whole folder, so every file of the vehicle goes
with it.

### 8.4 Storage quota (100 MB per user)

`supabase/file_quota.sql` records every file with its exact size. All accounting runs in Postgres functions that first lock the user's usage row (`SELECT … FOR UPDATE`):

1. **Upload:** after the token, path, size and type checks, the function *reserves* the file's size. The reservation fails if `used + size > limit` (413 `quota_exceeded` with `limitBytes`, `usedBytes`, `requestedBytes`) or if the path is already recorded (409). Because the check and the increment happen under the lock, concurrent uploads of one user are counted one after another and cannot exceed the limit together. Different users never share a row or wait for each other.
2. **Stored:** the reservation becomes a stored file. If storing failed, the function checks whether the file exists anyway: counted if it does, released if not.
3. **Delete:** the file is removed first and its size released afterwards. A failure in between leaves the size counted (never the other way round); a retry finishes it. Releasing twice is harmless.
4. **Delete vehicle folder:** the recorded files are read *before* the folder is listed and emptied, and released after it is empty; files uploaded meanwhile stay counted.
5. **Interrupted requests:** a reservation older than 15 minutes (longer than any function can run) is settled at the user's next upload: counted if its file exists, released if not.

Only the service role can use these tables and functions; RLS is on with no policy, and privileges are revoked from `anon` and `authenticated`. Every function also requires paths below `users/{that user}/`.

`supabase/storage_policies.sql` creates the private bucket with the 10 MB and type limits and **no** policy for client roles. Both SQL scripts have been applied and `carcare-files` is deployed in project `zcwzyydaknygvvddimeo`.

### 8.5 Limitations

- **Quota, not verified under load on Supabase:** the SQL was run on PGlite (Postgres compiled to WebAssembly) for boundaries, idempotency, isolation and privileges, but PGlite has a single connection, so the row lock under truly concurrent sessions is verified only by the locking-sensitive tests of the in-memory version and by Postgres semantics, not on Supabase.
- **Orphan files:** these count toward the user's quota and are only removed when their vehicle is deleted:
  - an upload aborted by the app after the function had already received the whole file (the function finishes storing it);
  - the replaced vehicle photo when its best-effort deletion fails;
  - an unsaved vehicle photo when the clean-up check cannot reach the server, or when the save reaches the server after the check;
  - a maintenance attachment that was uploaded and then discarded in its form.
- **Files stored meanwhile in a folder being deleted** stay counted until removed.
- **Token revocation:** the function checks signature and expiry but not revocation (no Admin SDK). A revoked or disabled account keeps access until its ID token expires (at most one hour).
- **Not verified on Supabase:** 10 MB files, cleanup after deleting a vehicle, the 401 check, and the quota under concurrent uploads ([environments.md](environments.md#supabase-file-storage-setup), step 6).

## 9. AI

`lib/shared/ai/` is shared by [INV](../features/INV-invoice-scanning.md) and
[AI](../features/AI-ai-assistant.md):

- `AiService` – provider-independent request (`AiRequest`: purpose, turns of
  text and file parts, system instruction, optional JSON schema,
  temperature, timeout) and failures (`AiFailure` / `AiException`).
- `FirebaseAiService` – Gemini through Firebase AI Logic (`firebase_ai`);
  the Gemini key never reaches the app. Maps SDK errors to `AiFailure`,
  including the App Check and sign-in token errors that the SDK lets
  through: no connection → `network`; App Check refusing the app →
  `notConfigured` (no retry); App Check throttling → `unavailable`
  (BUG-F7-01, [INV §5.2.5](../features/INV-invoice-scanning.md#525-bugs)).
- `GuardedAiService` – wraps any service: 30 s timeout (NFR-02), at most
  10 requests per minute from the app, shared by all AI features (main PRD §14
  "limit AI calls"), any unexpected error becomes an `AiException` (G6),
  debug logs contain the purpose and failure only (NFR-05).
- `SimulatedAiService` – local stand-in per `AiPurpose`, for emulator runs
  and tests. Nothing leaves the device.
- `AiMessages.aiFailureMessage` (`lib/shared/presentation/ai_messages.dart`) –
  localized messages for every failure.
- Boolean values in response schemas were added for the assistant.

Purposes: `AiPurpose.invoiceExtraction` for INV, `AiPurpose.assistant` and
`AiPurpose.historyAnalysis` for AI, each with its own prompts and schema.
Assistant conversations stay in memory (AI-FR-09), so no storage or rules are
needed for them. The AI features are hidden when the build has no AI model
(`aiModel: ''`). Model and App Check setup:
[environments.md](environments.md) and [INV §6](../features/INV-invoice-scanning.md#6-setup-and-operations).

## 10. Language and appearance

Hebrew (right to left, default) and English. All texts come from
`lib/l10n/app_he.arb` and `app_en.arb`. The language and the theme (light, dark
or system) are stored on the device.

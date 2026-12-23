# My Garage – Vehicle Management (GAR)

| | |
|---|---|
| Status | ✅ Implemented (PRD v1.1). My Garage and Fuel & Charging are released together; the rules of 22/12/2026 are not deployed (§4) |
| Source | `CarCare_PRD_MyGarage_v1.1` (22/12/2026); main PRD V1.2: FR-006 – 010, FR-032, FR-033, US-02, SCR-02 – 05, OQ-17 |
| Responsible | Selen Amasha |
| Old number | F1 |
| Last checked | 22/12/2026 |

This document describes how the feature is built, the file service that all
features share (§4, §5), how to run and test the app (§6), and the status of
every requirement (§9).

## 1. What the feature contains

| Screen | File | Requirements |
|---|---|---|
| SCR-02 Dashboard | `lib/features/dashboard/presentation/dashboard_screen.dart` | GAR-FR-04, GAR-AC-01 |
| SCR-03 Vehicle list (Active / Archive tabs) | `lib/features/vehicles/presentation/vehicle_list_screen.dart` | GAR-FR-03 |
| SCR-04 Add / edit | `lib/features/vehicles/presentation/vehicle_form_screen.dart` | GAR-FR-01/02/06/07/11/13 |
| SCR-05 Details | `lib/features/vehicles/presentation/vehicle_details_screen.dart` | GAR-FR-05/06/08/09 |

Confirmed decisions:
- Vehicle type: mandatory, one of Petrol, Diesel, Hybrid, Plug-in hybrid, Electric. There is no "Not specified" choice. It replaced the optional fuel type of PRD v1.0 and is still stored in the field `fuelType` (decided 22/12/2026).
- Powertrain: mandatory for both hybrid types (electric + petrol or electric + diesel); not asked for, and not stored, for the other types.
- Battery capacity: optional, only for an electric vehicle, more than 0 and up to 1,000 kWh, two decimals. The PRD sets no upper limit; 1,000 kWh is a technical safeguard.
- No migration and no exception for vehicles stored without a type: there is no such data (decided 22/12/2026). See §8.
- No vehicle limit.
- No restore from the archive.
- An archived vehicle is read-only, and new vehicle-related records cannot be added to it.
- Supabase Storage stores files; Firebase Storage is not used. The app reaches it only through the `carcare-files` Supabase Edge Function, which verifies the Firebase ID token (no Firebase Blaze, no Supabase third-party auth).

## 2. Architecture

```
lib/shared/data/        DataFailure, DataException, 15 s timeout, Firestore error mapper
lib/shared/files/       AttachmentRules (JPG/PNG/PDF, 10 MB, type by content),
                        FileStore (interface), SupabaseFileStore (calls the
                        carcare-files Edge Function), AttachmentPicker
supabase/functions/carcare-files/
                        firebase_token.ts (Firebase ID token verification),
                        handler.ts (actions, ownership, size and type checks),
                        index.ts (Deno entry, Supabase Storage adapter), tests/
lib/shared/presentation data_messages.dart (localized failure texts)
lib/features/vehicles/
  domain/        Vehicle, VehicleDetails, VehicleStatus, VehicleType, Powertrain,
                 VehicleRepository (contract), VehicleValidators, VehicleStoragePaths
  data/          FirestoreVehicleRepository, VehicleFirestoreMapper,
                 vehicle_child_collections.dart (cascade-deletion registry)
  application/   GarageController (one live listener, dashboard selection,
                 resumes interrupted deletions), VehicleFormController,
                 VehicleActionsController, GarageServices (+ image loader)
  presentation/  screens, vehicle_messages.dart, widgets/
```

`main.dart` builds `GarageServices` and passes it through `CarCareApp`, then
`AuthGate`, then `DashboardScreen` (keyed by uid). Tests replace the
services with in-memory fakes (`test/helpers/`).

### Saving rules (no offline mode, no false success)

- Firestore runs with `persistenceEnabled: false`.
- Every write first reads the document from the server, then runs in a transaction. It completes only after the server confirms it. Without a connection, the server read fails immediately and no write is started.
- What the Android emulator showed:
  - With a real connection loss (airplane mode), a transaction fails with `unavailable` and is not applied later.
  - With the SDK's `disableNetwork()`, a transaction is queued and applied on reconnect. The server read prevents this.
- An operation that does not finish within 15 s is shown as failed, with retry. 15 s is the PROPOSED target of GAR-NFR-07, applied here as a client-side limit; it has not been measured on real networks.
- A new vehicle's id is generated once per form. Every retry saves the same id, so a double tap or a retry after a timeout never creates a second vehicle (GAR-NFR-05).

### Images

1. The image is picked with the camera or from the gallery. It is scaled to at most 2048 px and re-encoded as JPEG or PNG.
2. It is validated by content, and must be 10 MB or smaller.
3. It is uploaded to a new path, then the vehicle is saved with that path.
4. A replaced image is deleted afterwards on a best-effort basis. Anything left over is removed together with the vehicle folder when the vehicle is deleted.
5. An uploaded image that was never saved is deleted when the user leaves the form, removes the image or picks another one, after a server read confirms that the vehicle does not use it.

Other rules:
- Firestore stores only the storage path, never a URL.
- Images are downloaded as bytes through the function with the user's token and kept only in memory. No public or signed URL is ever created.
- When the camera is unavailable, the gallery is offered. When the gallery is unavailable, the user can continue without a photo.

### Permanent deletion (GAR-FR-09)

1. Mark the vehicle `status: deleted`. It disappears everywhere, and the rules allow removing it only in this state.
2. Delete every file under `users/{uid}/vehicles/{vehicleId}/` in storage.
3. Delete the documents of every collection listed in `vehicle_child_collections.dart`. The list contains `maintenance`, `reminders`, `fuel`, `charging`, `expenses` and `invoices`.
4. Delete the vehicle document.

Every step can be repeated safely. Success is shown only after step 4. On failure the user gets Retry, and a vehicle that is still `deleted` at the next start is finished automatically by `GarageController`.

## 3. Data layout

Firestore: `users/{uid}/vehicles/{vehicleId}`

| Field | Type | Notes |
|---|---|---|
| ownerId | string | = uid (GAR §9.1 "owner ID") |
| make, model | string | required, 1–50 chars |
| year | int | required, 4 digits |
| licensePlate | string \| null | ≤ 20 chars |
| odometerKm | int \| null | ≥ 0 |
| fuelType | `petrol` \| `diesel` \| `hybrid` \| `plugInHybrid` \| `electric` | required; the vehicle type (GAR-FR-13) |
| powertrain | `electricPetrol` \| `electricDiesel` \| null | required for `hybrid` and `plugInHybrid`, null for the others |
| batteryCapacityKwh | number \| null | only for `electric`; more than 0, up to 1,000 |
| insuranceExpiry, licenseExpiry | `YYYY-MM-DD` \| null | calendar dates; sources of the reminders (REM) |
| imagePath | string \| null | `users/{uid}/vehicles/{id}/image/{20 chars}.jpg\|png` |
| status | `active` \| `archived` \| `deleted` | |
| createdAt, updatedAt | timestamp | server time only |

The 50- and 20-character limits are technical safeguards, not PRD rules.

What the vehicle type decides (`VehicleType` in `domain/vehicle.dart`):

| Type | New refuels | New charges | Figure shown |
|---|---|---|---|
| Petrol, Diesel, Hybrid | yes | no | km per litre |
| Plug-in hybrid | yes | yes | estimated energy cost per 100 km |
| Electric | no | yes | kWh per 100 km |

The rules refuse a new refuel or charge that does not fit the type. Records from
before a type change are still shown and can be edited or deleted (GAR-AC-15).
Details: [records-maintenance-fuel-expenses.md §4](records-maintenance-fuel-expenses.md#4-fuel--charging-log-fuel).

Changing the type in the form keeps the values typed for the other type until
the form is closed. Only the values that apply to the chosen type are saved.

Storage (Supabase bucket `carcare-files`, private): the same
`users/{uid}/vehicles/{vehicleId}/…` prefix. Only the Edge Function reaches the bucket.

## 4. Security rules

`firestore.rules`:
- Owner only.
- Full field validation, as listed in the data layout above.
- Allowed status transitions:
  - active → archived
  - active → deleted
  - archived → deleted
- Removal only from `deleted`.
- The six sub-collections have their own rules, described in each feature's document.
- No broad `{document=**}` allow.

The rules were tested against the Firestore Emulator (`test_emulator/firestore_rules_test.dart`) and were **deployed to Production** (`carcare-f449a`) on 2026-12-14, with the owner's approval. The live ruleset was checked to be identical to `firestore.rules` on that date. The file has changed since then; later deployments are described in `f7-invoice-scanning.md` §6 and `prd-status.md` §6. **The rules of 22/12/2026 (vehicle type, charging, home tariff) are not deployed. They must be deployed before this version of the app is used:** the older rules reject every vehicle save that contains the new fields, and every charge. Later changes go through this file and need approval to deploy:

```
firebase deploy --only firestore:rules --project carcare-f449a
```

### File access (Edge Function `carcare-files`)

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
- **Quota.** At most 100 MB in total per Firebase user (`CARCARE_USER_QUOTA_BYTES`). See below.
- **Privacy.** Errors and logs never contain paths, uids or tokens.

The app maps the answers to `DataFailure`: 401/403 → permission, 404 → not found, 413 `quota_exceeded` → storage full, other 413 → too large, 415 → unsupported type, 500/502/503/504 → file storage unavailable, no connection or timeout → network. A failed request is never reported as success.

### Timeouts

| Operation | Limit | Why |
|---|---|---|
| Saving vehicle data (Firestore) | 15 s (`serverConfirmationTimeout`) | PRD GAR-NFR-07 (PROPOSED target), unchanged |
| File upload or download | 120 s (`fileTransferTimeout`; set per environment in `SupabaseStorageConfig.transferTimeout`) | 10 MB needs about 84 s at 1 Mbit/s; 120 s allows about 0.75 Mbit/s and ends before Supabase's 150 s request limits |
| File deletion, vehicle folder deletion (function call) | 15 s | small requests; vehicle deletion as a whole keeps its 60 s limit |

When a limit is reached, the HTTP request is aborted (`AbortableRequest`), so an upload still being sent stops, and the operation fails with "network" and Retry. Saving a vehicle with a photo can therefore take up to 120 s + 15 s; the form shows progress and cannot be left while saving (unchanged). There is no Cancel button (unchanged).

### Storage quota (100 MB per user)

`supabase/file_quota.sql` records every file with its exact size. All accounting runs in Postgres functions that first lock the user's usage row (`SELECT … FOR UPDATE`):

1. **Upload:** after the token, path, size and type checks, the function *reserves* the file's size. The reservation fails if `used + size > limit` (413 `quota_exceeded` with `limitBytes`, `usedBytes`, `requestedBytes`) or if the path is already recorded (409). Because the check and the increment happen under the lock, concurrent uploads of one user are counted one after another and cannot exceed the limit together. Different users never share a row or wait for each other.
2. **Stored:** the reservation becomes a stored file. If storing failed, the function checks whether the file exists anyway: counted if it does, released if not.
3. **Delete:** the file is removed first and its size released afterwards. A failure in between leaves the size counted (never the other way round); a retry finishes it. Releasing twice is harmless.
4. **Delete vehicle folder:** the recorded files are read *before* the folder is listed and emptied, and released after it is empty; files uploaded meanwhile stay counted.
5. **Interrupted requests:** a reservation older than 15 minutes (longer than any function can run) is settled at the user's next upload: counted if its file exists, released if not.

Only the service role can use these tables and functions; RLS is on with no policy, and privileges are revoked from `anon` and `authenticated`. Every function also requires paths below `users/{that user}/`.

`supabase/storage_policies.sql` creates the private bucket with the 10 MB and type limits and **no** policy for client roles. Both SQL scripts have been applied and `carcare-files` is deployed in project `zcwzyydaknygvvddimeo` (see §5).

## 5. Supabase setup and deployment (done; project `zcwzyydaknygvvddimeo`)

The Supabase URL is set in `lib/app/environment/environments.dart` (`supabaseUrl` = `https://zcwzyydaknygvvddimeo.supabase.co`); see `docs/environments.md`. It is public; no service-role key, secret key or storage URL is in the app. There are no `SUPABASE_*` dart-defines any more.

Status: the setup in steps 1–5 below is done. `supabaseUrl` is set, the project is linked, `storage_policies.sql` and `file_quota.sql` were run, the `FIREBASE_PROJECT_ID=carcare-f449a` function secret is set, and `carcare-files` is deployed. On an Android emulator signed in to `carcare-f449a` with a test account, a vehicle photo was uploaded, shown and replaced, and the old image was deleted. An invoice was also uploaded and shown there on 15/12/2026 (`f7-invoice-scanning.md` §5.1). Not recorded yet: the access checks at the end of step 3, and the other smoke tests in step 6 (401 without a token, cleanup after deleting a vehicle, 10 MB files, quota).

If `supabaseUrl` were empty again, the form would show "Photos aren't available in this version of the app because file storage isn't set up", and vehicles could still be saved.

Steps for the project owner (each one only after approval; kept for reference and for setting the project up again):

1. Use the team's single Supabase project (do not create additional projects). Note its project ref and set `supabaseUrl` to `https://<project-ref>.supabase.co`.
2. Install the Supabase CLI and sign in: `supabase login`, then, in the repository root, `supabase link --project-ref <project-ref>`. Set `project_id` in `supabase/config.toml` to the same value if wanted.
3. In the SQL editor, run `supabase/storage_policies.sql`, then `supabase/file_quota.sql`. Run the check query at the end of `storage_policies.sql` and confirm that no policy on `storage.objects` grants anon or authenticated access to `carcare-files`. Confirm that `anon` and `authenticated` cannot select from `carcare_file_usage` or execute `carcare_reserve_file`.
4. Set the function secret (the Firebase project id is public; it is not a credential):
   `supabase secrets set FIREBASE_PROJECT_ID=carcare-f449a`
   `SUPABASE_URL` and the server key are provided to Edge Functions by Supabase: the function uses `SUPABASE_SECRET_KEYS` (`default` entry) and falls back to the legacy `SUPABASE_SERVICE_ROLE_KEY` (`service_key.ts`). Never copy them into the app or the repository. `CARCARE_BUCKET` (default `carcare-files`) and `CARCARE_USER_QUOTA_BYTES` (default 104857600, 100 MB) are optional.
5. Deploy the function:
   `supabase functions deploy carcare-files --no-verify-jwt`
   `--no-verify-jwt` (also set in `supabase/config.toml`) only turns off Supabase's own JWT check, which would reject Firebase tokens; the function checks the Firebase token itself.
6. Smoke test with a test account, not real user data:
   - without a token: `curl -i -X POST https://<project-ref>.supabase.co/functions/v1/carcare-files/delete -d '{}'` must answer 401;
   - in the app (`flutter run`, signed in to `carcare-f449a` with a test account): add a vehicle with a photo, check that it shows, replace it, delete the vehicle, and confirm in the Supabase dashboard that `users/<test uid>/vehicles/<id>/` is empty and that the test user's `used_bytes` is back to 0;
   - 10 MB: upload a 10 MB JPG, PNG and PDF through the function (on a fast and on a throttled connection) and download them again. **Until this passes, 10 MB uploads on Supabase are unverified;**
   - quota: with `CARCARE_USER_QUOTA_BYTES` set low for the test (e.g. 30 MB), upload until 413 `quota_exceeded`, send several uploads at the same time, and compare `used_bytes` with the files in the bucket.
7. To undo: `supabase functions delete carcare-files`; the bucket can be emptied and deleted from the dashboard; the quota objects can be dropped (`drop function public.carcare_…`, `drop table public.carcare_file_objects, public.carcare_file_usage`).

Local run of the function (optional, needs Docker and the Supabase CLI, neither installed on the development machine used so far): `supabase start`, then `supabase functions serve carcare-files --no-verify-jwt --env-file <file with FIREBASE_PROJECT_ID>`. Tokens from the Firebase Auth Emulator are unsigned and are rejected by design, so photos work only with real Firebase sign-in (a test account).

## 6. Running locally (emulators only)

The emulators are optional (`docs/environments.md`). `firebase.json` sets only the Authentication port (9099); Firestore uses its default port, 8080 (checked 22/12/2026). Current test results: [README.md](README.md#tests).

```
firebase emulators:start --only auth,firestore --project carcare-f449a

# App against the emulators (debug builds only; Android emulator, host 10.0.2.2)
flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true

# Tests
flutter test                                   # unit + widget (fakes)
# Firestore rules (DELETES emulator data, so it runs on a separate,
# self-stopping emulator instance: ports 8180/9199, firebase.isolated.json)
firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated --only firestore "flutter test test_emulator"
# Device integration tests (also on the isolated instance). They install the
# app on the device, replacing an installed copy, and uninstall it afterwards.
# Run one *_flow_test.dart at a time: the whole folder also contains the
# opt-in gemini_*_test.dart files, which contact the real project.
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/vehicles_flow_test.dart -d <android-emulator-id>"

# Edge Function (Node 24 or later, no dependencies; test keys only)
node --test "supabase/functions/carcare-files/tests/*.test.ts"

# Dart client against the real function handler (local server, in-memory storage)
node supabase/functions/carcare-files/tests/local_server.ts 54329 > server.json   # keep running
CARCARE_CONTRACT="$(head -1 server.json)" flutter test test_contract

# Quota SQL: not part of the repository's tests (needs Postgres); it was
# checked once on PGlite, see §8.
```

## 7. Contract for features that use a vehicle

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
- **Screens:** dashboard sections go into `DashboardScreen`; links from SCR-05 go into `VehicleRecordsLinks` (GAR-AC-04).

## 8. Known limitations

- **Vehicles without a type:** the app and the rules treat them as invalid. If such a vehicle did exist in Firestore (for example an old test vehicle), its owner's garage would show a loading error, and the rules would reject archiving or deleting it, which also blocks deleting that account.
- **Images:** upload, display and replacement were verified on an Android emulator against the real project (§5). Not verified on Supabase: 10 MB files, cleanup after deleting a vehicle, the 401 check, and the error answers for a file that already exists or is missing.
- **Quota, not verified under load on Supabase:** the SQL was run on PGlite (Postgres compiled to WebAssembly) for boundaries, idempotency, isolation and privileges, but PGlite has a single connection, so the row lock under truly concurrent sessions is verified only by the locking-sensitive tests of the in-memory version and by Postgres semantics, not on Supabase.
- **Orphan files:** these count toward the user's quota and are only removed when their vehicle is deleted:
  - an upload aborted by the app after the function had already received the whole file (the function finishes storing it);
  - the replaced photo when its best-effort deletion fails;
  - an unsaved photo when the clean-up check cannot reach the server, or when the save reaches the server after the check;
  - a maintenance attachment that was uploaded and then discarded in its form.
- **Files stored meanwhile in a folder being deleted** stay counted until removed.
- **Token revocation:** the function checks signature and expiry but not revocation (no Admin SDK). A revoked or disabled account keeps access until its ID token expires (at most one hour).
- **Deletion text:** the confirmation explains the deletion policy in the app's own words; it was not compared with the wording of the main PRD.
- **Dashboard selection:** kept in memory; it is not restored after the app restarts.
- **Android camera:** if Android ends the app while the camera is open, the photo is lost (`retrieveLostData` is not handled), and the user can pick again.
- **iOS:**
  - The camera and photo permission texts are in English only.
  - Builds on iOS have not been compiled or tested here; the PRD requires an Android demo only.
- **Not verified:** GAR-NFR-01 (3 s for 95% of SCR-03 loads) and the 15 s target have not been measured on a real device or network.

## 9. Requirement status (PRD v1.1, 22/12/2026)

| Requirement | Status | Notes |
|---|---|---|
| GAR-FR-01 Add a vehicle | ✅ | Make, model, year and vehicle type are required, a powertrain for hybrids; the rest is optional, no vehicle limit |
| GAR-FR-02 Required fields marked, errors next to the field | ✅ | Also vehicle type and powertrain |
| GAR-FR-03 Vehicle list with Active and Archive tabs | ✅ | |
| GAR-FR-04 Vehicle selection and empty state on the dashboard | ✅ | |
| GAR-FR-05 Vehicle details with links | ✅ | Maintenance, expenses, fuel and/or charging log, and reminders (reminders only while the vehicle is active) |
| GAR-FR-06 Edit, odometer | ✅ | A negative odometer is rejected. Changing the vehicle type does not touch existing refuels and charges |
| GAR-FR-07 Vehicle photo | ✅ | JPG and PNG |
| GAR-FR-08 Archive | ✅ | Read-only, no restore |
| GAR-FR-09 Permanent deletion | ✅ | |
| GAR-FR-10 Owner only | ✅ | |
| GAR-FR-11 Network failure | ✅ | |
| GAR-FR-12 Available on another device | ✅ | |
| GAR-FR-13 Vehicle type and powertrain | ✅ | Refuelling and charging by type |

| Acceptance criteria | Status |
|---|---|
| GAR-AC-01 – 15 | ✅ Covered by automated tests. GAR-AC-09 – 11 also have device tests ([README.md](README.md#tests)) |

Tests: `test/features/vehicles/` (domain, controllers, screens, responsive and
accessibility), `test/shared/files_test.dart`,
`test_emulator/firestore_rules_test.dart`,
`integration_test/vehicles_flow_test.dart`.

The differences between the PRD and the code are collected in
[prd-status.md](prd-status.md).

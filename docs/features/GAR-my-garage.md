# My Garage – Vehicle Management (GAR)

| | |
|---|---|
| Feature ID | `GAR` |
| Status | ✅ Implemented (PRD v1.1). Released together with [FUEL](FUEL-fuel-and-charging.md) (decided 22/12/2026); the Firestore rules of 22/12/2026 are not deployed (§6) |
| Feature PRD | `CarCare_PRD_MyGarage_v1.1.docx` (22/12/2026), based on main PRD V1.2 |
| Main PRD V1.2 | FR-006 – FR-010, FR-032, FR-033, US-02, SCR-02 – SCR-05, OQ-17 |
| Responsible | Selen Amasha |
| Code | `lib/features/vehicles/`, `lib/features/dashboard/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)) |

Status legend: [README.md](../README.md#status-legend). The infrastructure that
all features share (saving rules, file service, storage quota) is described in
[architecture.md](../architecture/architecture.md); the Supabase setup and the
local commands are in [environments.md](../architecture/environments.md).

## 1. Scope

**Included (PRD §3.1):** add a vehicle with make, model, year and vehicle type
(and a powertrain for hybrids); edit it and update the odometer; vehicle photo;
vehicle list with Active and Archive tabs; vehicle details with links to the
other features; archive; permanent deletion after explicit confirmation;
vehicle selection and the empty state on the dashboard; owner-only access,
network errors and sync between devices.

**Not included (PRD §3.2):** fleets, user roles or shared vehicles; automatic
connection to government databases or the car; offline mode. Reminders created
from the insurance and licence dates belong to
[REM](REM-service-reminders.md).

**Depends on:** account registration and sign-in
([account-and-settings.md](../architecture/account-and-settings.md)). Every
other feature stores its records under a vehicle.

## 2. Screens

| Screen | File | Requirements |
|---|---|---|
| SCR-02 Home | `lib/features/dashboard/presentation/dashboard_screen.dart` | GAR-FR-04, GAR-AC-01 |
| My car | `lib/features/vehicles/presentation/my_car_screen.dart` | GAR-FR-04, GAR-AC-04 |
| SCR-03 Vehicle list (Active / Archive tabs) | `lib/features/vehicles/presentation/vehicle_list_screen.dart` | GAR-FR-03 |
| SCR-04 Add / edit | `lib/features/vehicles/presentation/vehicle_form_screen.dart` | GAR-FR-01/02/06/07/11/13 |
| SCR-05 Details | `lib/features/vehicles/presentation/vehicle_details_screen.dart` | GAR-FR-05/06/08/09 |

## 3. Implementation

```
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
`AuthGate`, then `MainShell` (keyed by uid). Tests replace the services
with in-memory fakes (`test/helpers/`). Saving follows the shared rules in
[architecture.md §6](../architecture/architecture.md#6-saving-data): server
confirmation, 15 s limit, one id per form (GAR-NFR-05).

### 3.1 Vehicle photo

1. The image is picked with the camera or from the gallery. It is scaled to at most 2048 px and re-encoded as JPEG or PNG.
2. It is validated by content, and must be 10 MB or smaller.
3. It is uploaded to a new path, then the vehicle is saved with that path.
4. A replaced image is deleted afterwards on a best-effort basis. Anything left over is removed together with the vehicle folder when the vehicle is deleted.
5. An uploaded image that was never saved is deleted when the user leaves the form, removes the image or picks another one, after a server read confirms that the vehicle does not use it.

Other rules:
- Firestore stores only the storage path, never a URL.
- Images are downloaded as bytes through the file service with the user's token and kept only in memory. No public or signed URL is ever created.
- When the camera is unavailable, the gallery is offered. When the gallery is unavailable, the user can continue without a photo.
- If file storage is not configured (`supabaseUrl` empty), the form shows "Photos aren't available in this version of the app because file storage isn't set up", and vehicles can still be saved.

### 3.2 Permanent deletion (GAR-FR-09)

1. Mark the vehicle `status: deleted`. It disappears everywhere, and the rules allow removing it only in this state.
2. Delete every file under `users/{uid}/vehicles/{vehicleId}/` in storage.
3. Delete the documents of every collection listed in `vehicle_child_collections.dart`. The list contains `maintenance`, `reminders`, `fuel`, `charging`, `expenses` and `invoices`.
4. Delete the vehicle document.

Every step can be repeated safely. Success is shown only after step 4. On failure the user gets Retry, and a vehicle that is still `deleted` at the next start is finished automatically by `GarageController`.

### 3.3 What the vehicle type decides

`VehicleType` in `domain/vehicle.dart`:

| Type | New refuels | New charges | Figure shown |
|---|---|---|---|
| Petrol, Diesel, Hybrid | yes | no | km per litre |
| Plug-in hybrid | yes | yes | estimated energy cost per 100 km |
| Electric | no | yes | kWh per 100 km |

The rules refuse a new refuel or charge that does not fit the type. Records from
before a type change are still shown and can be edited or deleted (GAR-AC-15).
Details: [FUEL-fuel-and-charging.md](FUEL-fuel-and-charging.md).

Changing the type in the form keeps the values typed for the other type until
the form is closed. Only the values that apply to the chosen type are saved.

## 4. Data and security rules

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

Files: the private Supabase bucket `carcare-files`, under the same
`users/{uid}/vehicles/{vehicleId}/…` prefix, reached only through the
`carcare-files` Edge Function
([architecture.md §8](../architecture/architecture.md#8-files)).

`firestore.rules` for vehicles:
- Owner only.
- Full field validation, as listed in the table above.
- Allowed status transitions: active → archived, active → deleted, archived → deleted.
- Removal only from `deleted`.
- The six sub-collections have their own rules, described in each feature's document.
- No broad `{document=**}` allow.

## 5. Tests

| File | Covers |
|---|---|
| `test/features/vehicles/` | Domain, controllers, screens, responsive layout and accessibility |
| `test/shared/files_test.dart` | File rules and the file service client |
| `test_emulator/firestore_rules_test.dart` | Security rules |
| `integration_test/vehicles_flow_test.dart` | End to end on an Android emulator with local Firebase emulators; also account deletion |

GAR-AC-01 – 15 are covered by automated tests; GAR-AC-09 – 11 also have device
tests. Commands and current results: [README.md](../README.md#tests).

## 6. Setup and operations

- **Rules deployment.** The rules were tested against the Firestore Emulator
  and **deployed to Production** (`carcare-f449a`) on 14/12/2026, with the
  owner's approval; the live ruleset was checked to be identical to
  `firestore.rules` on that date. The file has changed since then (see
  [INV §6](INV-invoice-scanning.md#6-setup-and-operations) and
  [prd-status.md §6](../prd-status.md#6-open-verification)). **The rules of
  22/12/2026 (vehicle type, charging, home tariff) are not deployed. They must
  be deployed before this version of the app is used:** the older rules reject
  every vehicle save that contains the new fields, and every charge. Deploying
  needs approval:
  `firebase deploy --only firestore:rules --project carcare-f449a`
- **Photo storage.** Supabase is set up and the function is deployed
  ([environments.md](../architecture/environments.md#supabase-file-storage-setup)).
  On an Android emulator signed in to `carcare-f449a` with a test account, a
  vehicle photo was uploaded, shown and replaced, and the old image was deleted.

## 7. Decisions

Confirmed decisions:
- Vehicle type: mandatory, one of Petrol, Diesel, Hybrid, Plug-in hybrid, Electric. There is no "Not specified" choice. It replaced the optional fuel type of PRD v1.0 and is still stored in the field `fuelType` (decided 22/12/2026).
- Powertrain: mandatory for both hybrid types (electric + petrol or electric + diesel); not asked for, and not stored, for the other types.
- Battery capacity: optional, only for an electric vehicle, more than 0 and up to 1,000 kWh, two decimals. The PRD sets no upper limit; 1,000 kWh is a technical safeguard.
- No migration and no exception for vehicles stored without a type: there is no such data (decided 22/12/2026). See §8.
- No vehicle limit.
- No restore from the archive.
- An archived vehicle is read-only, and new vehicle-related records cannot be added to it.
- Supabase Storage stores files; Firebase Storage is not used (D-04 in [prd-status.md](../prd-status.md#3-requirements-implemented-differently)).
- Vehicle photos accept JPG and PNG only, because a PDF cannot be shown as a photo (D-10).

## 8. Known limitations

- **Vehicles without a type:** the app and the rules treat them as invalid. If such a vehicle did exist in Firestore (for example an old test vehicle), its owner's garage would show a loading error, and the rules would reject archiving or deleting it, which also blocks deleting that account.
- **Images:** upload, display and replacement were verified on an Android emulator against the real project (§6). Not verified on Supabase: 10 MB files, cleanup after deleting a vehicle, the 401 check, and the error answers for a file that already exists or is missing.
- **Orphan photos:** the replaced photo when its best-effort deletion fails, and an unsaved photo when the clean-up check cannot reach the server or when the save reaches the server after the check. They count toward the quota until the vehicle is deleted. Other file-service limitations: [architecture.md §8.5](../architecture/architecture.md#85-limitations).
- **Deletion text:** the confirmation explains the deletion policy in the app's own words; it was not compared with the wording of the main PRD.
- **Dashboard selection:** kept in memory; it is not restored after the app restarts.
- **Android camera:** if Android ends the app while the camera is open, the photo is lost (`retrieveLostData` is not handled), and the user can pick again.
- **iOS:** the camera and photo permission texts are in English only. Builds on iOS have not been compiled or tested; the PRD requires an Android demo only.
- **Not measured:** GAR-NFR-01 (3 s for 95% of SCR-03 loads) and the 15 s target (GAR-NFR-07) on a real device or network.

## 9. Requirement status (PRD v1.1)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| GAR-FR-01 Add a vehicle | ✅ | Make, model, year and vehicle type are required, a powertrain for hybrids; the rest is optional, no vehicle limit |
| GAR-FR-02 Required fields marked, errors next to the field | ✅ | Also vehicle type and powertrain |
| GAR-FR-03 Vehicle list with Active and Archive tabs | ✅ | |
| GAR-FR-04 Vehicle selection and empty state on the dashboard | ✅ | |
| GAR-FR-05 Vehicle details with links | ✅ | Maintenance, expenses, fuel and/or charging log, and reminders (reminders only while the vehicle is active) |
| GAR-FR-06 Edit, odometer | ✅ | A negative odometer is rejected. Changing the vehicle type does not touch existing refuels and charges |
| GAR-FR-07 Vehicle photo | ✅ | JPG and PNG (D-10) |
| GAR-FR-08 Archive | ✅ | Read-only, no restore |
| GAR-FR-09 Permanent deletion | ✅ | |
| GAR-FR-10 Owner only | ✅ | |
| GAR-FR-11 Network failure | ✅ | |
| GAR-FR-12 Available on another device | ✅ | |
| GAR-FR-13 Vehicle type and powertrain | ✅ | Refuelling and charging by type |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| GAR-AC-01 – GAR-AC-15 | ✅ | Automated tests; GAR-AC-09 – 11 also device tests (22/12/2026) |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| GAR-NFR-01 Performance, SCR-03 in 3 s | Not measured | |
| GAR-NFR-02 TLS, owner-only rules | ✅ | Rules tests |
| GAR-NFR-03 No account data or plates in logs and analytics | ✅ | The app has no analytics; debug logs carry the operation and an error code only (checked 23/12/2026) |
| GAR-NFR-04 Accessibility | 🟡 | Automated accessibility checks pass; no TalkBack walkthrough recorded |
| GAR-NFR-05 Server confirmation, no duplicates | ✅ | |
| GAR-NFR-06 Usability: required fields marked, errors next to the field | ✅ | |
| GAR-NFR-07 Weak connection, 15 s | 🟡 | Implemented; not measured on a real network |
| GAR-NFR-08 Files: secure storage, JPG/PNG/PDF up to 10 MB | 🟡 | Photos JPG/PNG only (D-10); 10 MB not verified on Supabase |
| GAR-NFR-09 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

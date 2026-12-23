# PRD – F1: My Garage (Vehicle Management)

> **Historical planning draft (13/12/2026), superseded.** Kept unchanged below.
> The official requirements are in `CarCare_PRD_MyGarage_v1.1`; this draft
> uses the same ID prefix with **different meanings**. It differs from the
> official PRD, for example: a required licence plate, a nickname and a colour, a limit of 10 vehicles, no photos, no archive, and offline use.
> What was built: [features/GAR-my-garage.md](../../features/GAR-my-garage.md).

| | |
|---|---|
| Product | CarCare – Smart Vehicle Management |
| Feature ID | F1 (requirement prefix `GAR-`) |
| Responsible student | **Selen Amasha** |
| Version / date | 1.0 · 13/12/2026 |
| Status | **Planned – not implemented** |
| PRD v1.1 mapping | FR-006 / SCR-04 ("Add vehicle"); other IDs to confirm (OQ-S3) |
| Depends on | Authentication (implemented) |
| Required by | F2 Maintenance Log, F3 Service Reminders |

## 1. Feature overview

My Garage lets a signed-in user save the vehicles they own or drive, see them on the dashboard, open a vehicle's details, edit them, keep the odometer reading current, and delete a vehicle. The vehicle is the anchor for every later CarCare feature (maintenance, reminders, fuel, expenses). The data is stored in the user's account (Cloud Firestore), so it is available after reinstalling or on another device.

It replaces the disabled "Add vehicle" button on the existing SCR-02 empty state.

## 2. Problem statement

Car owners keep vehicle details such as plate number, model year and current mileage in different places: the vehicle licence in the glovebox, photos on the phone, or memory. Families with two or more cars mix them up. When a garage, insurer or the annual test asks for the details, or when a service is due by mileage, the owner has to search for them. Today CarCare cannot store any vehicle, so no other vehicle-related feature can work.

## 3. Goals and non-goals

### Goals
- G1: A user can add a vehicle in under 1 minute with only 4 required fields.
- G2: All of a user's vehicles are visible on the dashboard immediately after sign-in.
- G3: Vehicle data is private to its owner and persists across sessions and devices.
- G4: Provide a stable vehicle model and repository that F2 and F3 build on.

### Non-goals (this feature)
- Vehicle photos (needs Cloud Storage, which requires the Blaze plan).
- Looking up vehicle data from government databases / plate APIs.
- Sharing a vehicle between users (e.g., family members).
- Documents (licence, insurance policy) storage.
- Maintenance, reminders, fuel, expenses (F2, F3, later).

## 4. User type

One user type: **signed-in vehicle owner**. They can create, read, update and delete **only their own** vehicles. A signed-out visitor can reach only SCR-01 (existing rule, PRD §4), so they never see vehicle data.

## 5. User stories

| ID | Story | Implements |
|---|---|---|
| GAR-US-01 | As a vehicle owner, I want to add my vehicle with its basic details, so that CarCare can track it. | GAR-FR-01, 02, 03 |
| GAR-US-02 | As a vehicle owner, I want to see all my vehicles on the dashboard, so that I can choose one quickly. | GAR-FR-04 |
| GAR-US-03 | As a vehicle owner, I want to open a vehicle and see its details, so that I have them at hand when a garage or insurer asks. | GAR-FR-05 |
| GAR-US-04 | As a vehicle owner, I want to edit details and update the odometer, so that the information stays correct. | GAR-FR-06, 07 |
| GAR-US-05 | As a vehicle owner, I want to delete a vehicle I sold, with a confirmation, so that my garage stays current and I don't delete by mistake. | GAR-FR-08 |

## 6. Functional requirements

| ID | Requirement | Priority |
|---|---|---|
| GAR-FR-01 | The system allows a signed-in user to add a vehicle with: manufacturer, model, year, licence plate (required); nickname, current odometer (km), fuel type, colour (optional). | Must |
| GAR-FR-02 | The system validates every field before saving and shows the error next to the field; errors update while the user types after the first failed save. | Must |
| GAR-FR-03 | The system warns when the user adds or edits a vehicle with a licence plate that already exists in their garage, and does not save a duplicate. | Should |
| GAR-FR-04 | The dashboard lists the user's vehicles (nickname or "manufacturer model", plate, year, odometer), sorted by creation date (oldest first). With no vehicles, the existing empty state is shown with an enabled "Add vehicle" button. | Must |
| GAR-FR-05 | The system shows a vehicle details screen with all saved fields and the actions Edit and Delete. It also hosts the F2 and F3 sections when those exist. | Must |
| GAR-FR-06 | The system allows editing every vehicle field, with the same validation as adding. | Must |
| GAR-FR-07 | The system allows a quick odometer update from the details screen; a new value lower than the saved one requires explicit confirmation. | Should |
| GAR-FR-08 | The system allows deleting a vehicle after a confirmation dialog that names the vehicle and states that its maintenance records and reminders are deleted too. | Must |
| GAR-FR-09 | The system limits each user to 10 vehicles and explains the limit when it is reached. | Could |
| GAR-FR-10 | Every vehicle read and write is allowed only to the signed-in owner (server-side rule). | Must |

## 7. Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| GAR-NFR-01 | Security | Firestore rules: only `request.auth.uid == uid` may read/write `users/{uid}/vehicles/**`. Verified on the emulator with two accounts and signed-out access. |
| GAR-NFR-02 | Privacy | No vehicle data is logged or sent anywhere except the user's Firestore documents. |
| GAR-NFR-03 | Performance | The vehicle list appears within 2 s of opening the dashboard on a normal connection (≤ 10 vehicles); cached data is shown immediately when available. |
| GAR-NFR-04 | Offline / weak connection | Firestore's local cache shows previously loaded vehicles offline. A save made offline is shown at once and synced later; the list marks it "Waiting to sync" (Should). The app never crashes on network loss; failed operations show the existing friendly network message. |
| GAR-NFR-05 | Reliability | Save/delete buttons are disabled with a spinner while a request runs (no double submit). Deleting a vehicle removes its sub-collections (F2/F3) in a batch; partial failure is reported and can be retried. |
| GAR-NFR-06 | Accessibility | 48 dp tap targets, labels for icon buttons, text contrast ≥ 4.5:1, no overflow at 2× text, screen-reader labels for list items ("Mazda 3, plate 12-345-67"). |
| GAR-NFR-07 | Localization | All text in Hebrew and English; RTL/LTR layout; licence plate and numbers always shown LTR; km formatted with thousands separators for the locale. |
| GAR-NFR-08 | Usability | Required fields marked; numeric keyboards for year and odometer; Design System V1 components and tokens only. |

## 8. User flow

```mermaid
flowchart TD
  A[Sign in] --> B{Has vehicles?}
  B -- No --> C[Dashboard empty state]
  C -- Add vehicle --> D[Vehicle form]
  B -- Yes --> E[Dashboard: vehicle list]
  E -- + Add --> D
  D -- Save valid --> E
  D -- Invalid --> D
  D -- Duplicate plate --> D
  E -- Tap vehicle --> F[Vehicle details]
  F -- Edit --> D2[Vehicle form - edit] --> F
  F -- Update odometer --> F
  F -- Delete --> G{Confirm?}
  G -- Yes --> E
  G -- No --> F
```

## 9. UI requirements

### Screens

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| SCR-02 Dashboard (updated) | Show the garage | Add vehicle, open vehicle, theme toggle | Vehicle form, Vehicle details |
| SCR-04 Vehicle form (add / edit) | Enter or change vehicle data | Save, Cancel/back | Dashboard or Vehicle details |
| SCR-05 Vehicle details | See one vehicle | Edit, Update odometer, Delete | Vehicle form, Dashboard |

### Wireframes (layout only)

```
SCR-02 Dashboard (with vehicles)      SCR-04 Vehicle form            SCR-05 Vehicle details
┌───────────────────────────┐        ┌───────────────────────────┐  ┌───────────────────────────┐
│ [car] My garage      [☀]  │        │ ←  Add vehicle            │  │ ←  Family car     [✎][🗑] │
├───────────────────────────┤        ├───────────────────────────┤  ├───────────────────────────┤
│ ┌───────────────────────┐ │        │ Nickname (optional)       │  │ Mazda 3 · 2019            │
│ │ Family car            │ │        │ [______________________]  │  │ Plate      12-345-67      │
│ │ Mazda 3 · 2019        │ │        │ Manufacturer *            │  │ Fuel       Petrol         │
│ │ 12-345-67   84,200 km │ │        │ [______________________]  │  │ Colour     White          │
│ └───────────────────────┘ │        │ Model *                   │  │ ┌───────────────────────┐ │
│ ┌───────────────────────┐ │        │ [______________________]  │  │ │ Odometer   84,200 km  │ │
│ │ Toyota Yaris · 2015   │ │        │ Year *        Plate *     │  │ │        [Update]       │ │
│ │ 98-765-43  152,000 km │ │        │ [____]        [________]  │  │ └───────────────────────┘ │
│ └───────────────────────┘ │        │ Odometer (km)             │  │ ── Maintenance (F2) ──    │
│                           │        │ [______________________]  │  │ ── Reminders (F3) ──      │
│          [+ Add vehicle]  │        │ Fuel type  [Petrol    ▾]  │  │                           │
└───────────────────────────┘        │ Colour     [__________]   │  └───────────────────────────┘
                                     │ [        Save         ]   │
                                     └───────────────────────────┘
```

Empty state: the existing SCR-02 card, with "Add vehicle" **enabled** and the "available soon" note removed.

## 10. Data requirements

Firestore path: `users/{uid}/vehicles/{vehicleId}` (auto ID).

| Field | Type | Required | Validation |
|---|---|---|---|
| `nickname` | string | no | trimmed, ≤ 30 chars |
| `make` | string | yes | trimmed, 1–40 chars |
| `model` | string | yes | trimmed, 1–40 chars |
| `year` | int | yes | 1950 … current year + 1 |
| `licensePlate` | string | yes | stored normalized: digits and Latin letters only, uppercase, 5–10 chars (Israeli plates are 7–8 digits; letters allowed for foreign plates). Displayed formatted (`12-345-67`). |
| `odometerKm` | int | no | 0 … 2,000,000 |
| `fuelType` | string enum | no | `petrol`, `diesel`, `hybrid`, `electric`, `lpg`, `other` |
| `color` | string | no | ≤ 20 chars |
| `createdAt` | timestamp | yes | server timestamp, set once |
| `updatedAt` | timestamp | yes | server timestamp on every write |

Entity: `Vehicle` (immutable, `copyWith`, `toMap`/`fromMap` with tolerant parsing of missing optional fields).
Relationships: `User 1 ─ * Vehicle`; `Vehicle 1 ─ * MaintenanceRecord` (F2); `Vehicle 1 ─ * Reminder` (F3).

Rules (draft, deployed only with approval):

```
match /users/{uid}/{document=**} {
  allow read, write: if request.auth != null && request.auth.uid == uid;
}
// plus, for vehicles: required fields present, types correct, year/odometer ranges
```

## 11. Acceptance criteria

| ID | Given | When | Then |
|---|---|---|---|
| GAR-AC-01 | a signed-in user with no vehicles | they open the app | the empty state shows an **enabled** "Add vehicle" button |
| GAR-AC-02 | the vehicle form with valid required fields | the user taps Save | the vehicle is stored under their uid, the form closes and the vehicle appears on the dashboard |
| GAR-AC-03 | the vehicle form | the user taps Save with an empty manufacturer and year 1800 | errors appear next to both fields, nothing is saved; fixing a field clears its error while typing |
| GAR-AC-04 | a vehicle with plate 1234567 exists | the user adds another with "12-345-67" | a duplicate-plate error is shown and nothing is saved |
| GAR-AC-05 | a saved vehicle | the user edits the model and saves | details and dashboard show the new model |
| GAR-AC-06 | odometer 84,200 | the user enters 80,000 | a confirmation asks if the lower value is correct; Cancel keeps 84,200 |
| GAR-AC-07 | a vehicle with maintenance records | the user deletes it and confirms | the vehicle and its sub-collections are gone; Cancel keeps everything |
| GAR-AC-08 | user A has vehicles | user B signs in on the same device | user B sees none of A's vehicles; a direct read of A's path is denied by rules |
| GAR-AC-09 | no network | the user opens the dashboard | previously loaded vehicles are shown; a failed operation shows the network message and can be retried; no crash |
| GAR-AC-10 | Hebrew or English, Light or Dark, small phone, 2× text | each F1 screen is shown | no overflow; correct direction; plate and numbers LTR |

## 12. Edge cases

- Leading/trailing spaces, Hebrew input in make/model (allowed), emoji (allowed in nickname only if within length).
- Plate typed with dashes/spaces → normalized before comparing and saving.
- Year next year (new model year) is allowed; year+2 is not.
- Double tap on Save → one document.
- Vehicle deleted on another device while the details screen is open → screen shows "This vehicle no longer exists" and returns to the dashboard.
- Missing optional fields in an older document → shown as "—", never a crash.
- Firestore permission-denied (e.g., rules not deployed) → generic error message, logged in debug only.
- Session expires / user signed out while a form is open → auth gate returns to SCR-01; unsaved input is discarded.

## 13. Implementation plan (F1)

Files (new unless stated):

```
lib/features/vehicles/
  domain/vehicle.dart                   Vehicle entity, FuelType enum, map conversion
  domain/vehicle_repository.dart        interface: watchVehicles(uid), add, update, delete, updateOdometer
  domain/vehicle_validators.dart        pure validators + plate normalization/formatting
  domain/data_failure.dart              shared failure enum (network, permissionDenied, notFound, unknown) – reused by F2/F3
  data/firestore_vehicle_repository.dart
  data/firestore_error_mapper.dart      FirebaseException code → DataFailure (pure, unit-tested)
  application/vehicle_list_controller.dart
  application/vehicle_form_controller.dart
  presentation/vehicle_list.dart        dashboard list + cards
  presentation/vehicle_form_screen.dart
  presentation/vehicle_details_screen.dart
lib/features/dashboard/presentation/dashboard_screen.dart   (new; reuses the empty-state card)
lib/app/app.dart, auth_gate.dart        (modified: inject repository, pass AuthUser)
lib/l10n/app_he.arb, app_en.arb         (modified: new strings)
firestore.rules, firebase.json          (modified: rules, Firestore emulator)
test/helpers/fake_vehicle_repository.dart
test/features/vehicles/*_test.dart
integration_test/vehicles_flow_test.dart
```

Order: entity + validators (+ unit tests) → repository interface + fake → controllers (+ tests) → form screen → dashboard list → details + delete → Firestore implementation + emulator integration test → rules → l10n/a11y/responsive tests → screenshots.

## 14. Testing requirements

| Type | Cases |
|---|---|
| Unit | Every validator boundary (year 1949/1950/current+1/current+2; plate normalization; odometer −1/0/2,000,000/2,000,001); `Vehicle.fromMap` with missing optional fields; error mapper codes |
| Controller | load → data / empty / error; save success / failure / double submit; duplicate plate; delete success / failure |
| Widget | form validation and live re-validation; empty state enabled button; list rendering; details; delete dialog confirm/cancel; odometer-lower confirmation; EN/HE, Light/Dark, 3 sizes, 2× text, a11y guidelines |
| Integration (emulators) | register → add vehicle → restart app → still listed → edit → delete; second account isolation |
| Rules (emulator) | owner allowed; other uid denied; signed-out denied; invalid year rejected |
| Manual | airplane mode add/list; TalkBack reads a vehicle card |

## 15. Definition of Done

Sprint DoD ([README §5](README.md#definition-of-done-applies-to-every-feature)) plus: the "Add vehicle" button is enabled; the `dashboardAddVehicleComingSoon` text is removed; rules reviewed and ready to deploy.

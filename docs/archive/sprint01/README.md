# CarCare – Sprint 01: Review, Feature Selection and Implementation Plan

> **Historical document (13/12/2026).** Kept unchanged below as the Sprint 01
> plan. "Planned" describes that date. The numbers F1–F3 are local to this
> plan: F1 = GAR, F2 = MNT and F3 = REM (Service Reminders, called F6 in later
> implementation notes). Current status and official feature IDs:
> [docs/README.md](../../README.md).

| | |
|---|---|
| Responsible student | **Selen Amasha** |
| Document version | 1.0 (draft for approval) |
| Date | 13/12/2026 |
| Status | **Planned – nothing in this document is implemented yet** (except §1) |
| Source of truth | CarCare PRD v1.1, Phase 1 record ([../phase1.md](../phase1.md)) |

Feature PRDs:

| # | Feature | PRD |
|---|---|---|
| F1 | My Garage – vehicle management | [PRD-F1-my-garage.md](PRD-F1-my-garage.md) |
| F2 | Maintenance Log | [PRD-F2-maintenance-log.md](PRD-F2-maintenance-log.md) |
| F3 | Service Reminders | [PRD-F3-service-reminders.md](PRD-F3-service-reminders.md) |

---

## 1. Pre-sprint fixes (implemented and verified, 13/12/2026)

| # | Issue (audit) | Fix | Verification |
|---|---|---|---|
| 1 | The decorative car's blue speed lines crossed the hero subtitle in English (Sign in, Register, Password reset; both themes). Cause: the symbol is anchored to the *end* edge and is never mirrored, so in LTR its trailing speed lines land inside the text block; in RTL they fall off-screen. | The faint background silhouette is drawn without speed lines (`showSpeedLines: false`). The logo keeps its Electric Blue speed lines; silhouette, glow and layout are unchanged. `auth_split_layout.dart` | Widget test (`auth.heroCar` has no speed lines, logo still does). Rendered before/after screenshots with the bundled fonts, EN/HE × Light/Dark, 412×915 dp. |
| 2 | Field errors stayed visible while typing and cleared only on the next submit. | `autovalidateMode: AutovalidateMode.onUserInteractionIfError` on the email and password fields: nothing is validated while the user first types; after a submit shows an error, that field re-validates on every change, so the message updates or disappears immediately. Submit still runs full validation. `email_field.dart`, `password_field.dart` | 3 new widget tests (no nagging before submit; live update/clear; invalid input still blocked). The existing KI-2 server-error tests still pass. |
| 3 | The reset confirmation said "request a new one **here**", with no link. | Text now names the real entry point: *"…you can request a new one with "Forgot password?" on the sign-in screen."* (HE: *"…דרך ״שכחת סיסמה?״ במסך הכניסה."*). Still neutral (US-01 AC-4). `app_en.arb`, `app_he.arb` | Existing confirmation tests; rendered EN/HE. |
| 4 | After sending, the reset header still showed "Enter your account email…". | Header switches to *"Check your email" / "Open the link in the email to choose a new password…"* (HE: *"כדאי לבדוק את הדוא״ל"*). A failed request keeps the original header. `forgot_password_screen.dart`, new keys `resetSentTitle`, `resetSentDescription` | Widget test asserts the new header after success and the old one after a network failure. |

Not changed: network-error mapping, authentication logic, Firebase configuration.

## 2. Existing project review (as of 13/12/2026)

### 2.1 Implemented functionality

| Area | Status |
|---|---|
| Registration, sign-in, password reset (Firebase Auth, email/password) | ✅ Implemented and tested (unit, widget, integration against Auth Emulator) |
| Error mapping (generic sign-in error, field-level server errors, network, too-many-requests, unknown) | ✅ |
| Auth gate: signed out → SCR-01, signed in → SCR-02; session restored on start | ✅ |
| SCR-02 dashboard – **empty state only**; "Add vehicle" disabled | ✅ (placeholder for F1) |
| Hebrew (RTL, default + fallback) / English (LTR) via gen-l10n | ✅ (no language selector UI) |
| Design System V1: tokens, Light/Dark/System theme, persisted preference, Heebo/Inter fonts, split auth layout, brand logo drawn in code | ✅ |
| Responsive / accessibility tests (3 phone sizes, 2× text, keyboard, tap targets, contrast) | ✅ |

### 2.2 Screens and navigation

```
AuthGate ──signed out──▶ AuthScreen (SCR-01, sign-in / register modes)
   │                         └─push─▶ ForgotPasswordScreen
   └──signed in───▶ DashboardEmptyScreen (SCR-02 empty state)
```

Navigation is `Navigator` + `MaterialPageRoute` (no router package).

### 2.3 Architecture (to be followed by every new feature)

```
lib/
  main.dart                 Firebase init, dev-only switches (emulator, locale)
  app/                      CarCareApp, AuthGate, theme + tokens, appearance
  features/<feature>/
    domain/                 Entities, repository interface, validators (pure Dart)
    data/                   Firebase implementation + pure error mapper
    application/            ChangeNotifier controllers (no widgets, no Firebase types)
    presentation/           Screens and feature widgets
  shared/                   Brand, AppPrimaryButton/AppSecondaryButton, AppCard, MessageBanner
  l10n/                     app_he.arb (template), app_en.arb, generated code
test/helpers/               Fake repositories, pumpCarCareApp, l10nFor
```

Principles already established: repository interfaces injected through `CarCareApp` (fakes in tests, no mocking package); `ChangeNotifier` + `ListenableBuilder` (no state-management package); no hard-coded strings; inputs that are LTR by nature stay LTR in Hebrew; double-submit guards; all errors mapped to friendly, localized messages.

### 2.4 Firebase

| Item | State |
|---|---|
| Project `carcare-f449a`, Android + iOS apps, `firebase_options.dart` | ✅ |
| Firebase Auth (email/password) | ✅ used |
| Cloud Firestore | Dependency `cloud_firestore` present but **unused**; **no collections, no data models** |
| `firestore.rules` | Deny-all, **not deployed** at Sprint 01 start. Since 2026-12-14 the F1 owner-only rules are deployed to Production (see `docs/f1-my-garage.md`) |
| Emulators in `firebase.json` | Auth only |
| Cloud Storage / Functions / Blaze plan | Not available (Spark plan) |

### 2.5 Incomplete / missing (relevant to Sprint 01)

- No data layer at all: no Firestore repository, no entities.
- ~~No sign-out~~ – **done 13/12/2026** (FR-004): account menu on SCR-02 with confirmation.
- Dashboard has no content beyond the empty state.
- No language selector (SCR-13).
- `docs/phase1.md` still describes the reset *dialog* and lists KI-1/KI-2 as open, although the code now has a reset screen and fixes for both (documentation drift, not a code issue).

### 2.6 Must not be duplicated

Authentication flows, error mapping, theme/appearance handling, brand/logo widgets, `AppPrimaryButton`/`AppSecondaryButton`/`AppCard`/`MessageBanner`, the empty-state card on SCR-02 (F1 reuses it), `pumpCarCareApp` test helper.

### 2.7 Technical dependencies for new work

- `cloud_firestore` (already in `pubspec.yaml`) – no new package is needed for F1–F3.
- The signed-in `uid` is available in `AuthGate` (`AuthUser.uid`) and must be passed down to data screens.
- Firestore Emulator must be added to `firebase.json` for safe local testing.
- Owner-only Firestore rules must be written, tested on the emulator and **deployed only with approval**.

## 3. Feature selection

### 3.1 Selection criteria

Genuinely new (not auth/dashboard polish) · core to Smart Vehicle Management (README goals) · real, testable behaviour with pure-Dart logic for unit tests · Firestore only, no new packages, no paid services · each feature delivers value on its own and can be demonstrated in separate commits.

### 3.2 Selected features

| | F1 My Garage | F2 Maintenance Log | F3 Service Reminders |
|---|---|---|---|
| Problem | Vehicle details scattered (licence, glovebox, memory) | Service history lost; no proof of maintenance; no cost overview | Owners miss oil changes, annual test (טסט), insurance renewals |
| Main functionality | Add / edit / delete vehicles; list on dashboard; vehicle details; odometer update | Add / edit / delete service records per vehicle; history sorted by date; total cost | Date- and/or mileage-based reminders; computed status (overdue / due soon / upcoming); dashboard "needs attention"; mark done |
| Screens | Dashboard (vehicle list), Vehicle form, Vehicle details | Maintenance list (in vehicle details), Record form | Reminders list (in vehicle details), Reminder form, dashboard attention card |
| Firestore | `users/{uid}/vehicles` | `users/{uid}/vehicles/{vid}/maintenance` | `users/{uid}/vehicles/{vid}/reminders` |
| Complexity | Medium (first Firestore feature: sets the pattern) | Medium | Medium–High (status logic, mileage + date) |
| Depends on | Auth (done) | F1 | F1 (F2 optional: "mark done" may create a record – Could) |

Full details (user stories, data, acceptance criteria, tests): see each PRD.

### 3.3 Alternatives considered

| Alternative | Why not chosen now |
|---|---|
| Fuel log & consumption | Good candidate; may belong to the teammate's scope. Easy to swap for F3 if the team prefers (same dependency on F1). |
| Expenses | Overlaps F2's cost tracking; better after F2. |
| Push notifications for reminders | Needs `flutter_local_notifications`, permissions, background scheduling: out of scope; F3 is in-app only (notifications = future). |
| Settings / sign-out / language | Important but small and auth-adjacent; recommended as an enabling task (§5, T0.4), not as a "new feature". |
| AI assistant / invoice scanning | Needs Blaze / instructor approval (OQ-06). |

## 4. Open questions – need your decision before Feature 01

| # | Question | Recommendation |
|---|---|---|
| OQ-S1 | In PRD v1.1, vehicles (FR-006, SCR-04) belong to **Milestone 2**, and you asked not to start Milestone 2. Is building F1–F3 as Sprint 01 approved by the team/instructor? | Confirm; otherwise F1–F3 cannot be implemented without touching Milestone 2 scope. |
| OQ-S2 | Which features does Lana Safadi own? F1–F3 must not overlap with hers. | Confirm before starting. |
| OQ-S3 | Map F1–F3 requirement IDs to PRD v1.1 FR/US/SCR IDs (PRD v1.1 is not in the repository; only FR-006/SCR-04 are known). | Use the feature-scoped IDs in the PRDs and add the v1.1 IDs once checked. |
| OQ-S4 | ~~Sign-out (FR-004) as a tiny enabling task?~~ | **Done 13/12/2026** – account menu on SCR-02. |
| OQ-S5 | Deploy `firestore.rules` (owner-only) to the real project when F1 is done? | Yes, after emulator tests pass; you run `firebase deploy --only firestore:rules`. |
| OQ-S6 | Offline: Firestore caches and queues writes by default. Accept "saved locally, syncs later" behaviour? | Yes (Should); see each PRD's NFRs. |

## 5. Implementation roadmap

### Development order

| Step | Work | Output | Suggested commit(s) |
|---|---|---|---|
| T0.1 | Add Firestore Emulator to `firebase.json`; `USE_FIRESTORE_EMULATOR` dev switch in `main.dart` (debug only, like the Auth switch) | Safe local data | `chore: add Firestore emulator for local development` |
| T0.2 | Owner-only rules `match /users/{uid}/{document=**}` + field validation for vehicles (rules file only) | `firestore.rules` | `feat(rules): owner-only access for user data` |
| T0.3 | Pass `AuthUser` from `AuthGate` to the signed-in area; inject a `FirebaseFirestore` instance through `CarCareApp` (fakes in tests) | Wiring | `refactor: pass signed-in user to dashboard` |
| T0.4 | ✅ Sign-out in dashboard app bar (done 13/12/2026) | FR-004 | `feat(auth): sign out` |
| F1 | My Garage – see PRD F1 §13 | Vehicles CRUD | 4–6 commits |
| F2 | Maintenance Log – see PRD F2 §13 | Records CRUD | 3–5 commits |
| F3 | Service Reminders – see PRD F3 §13 | Reminders + status | 4–6 commits |
| T9 | Update README / docs, screenshots in `docs/evidence/` | Docs | `docs: sprint 01 record` |

Estimated effort: T0 ≈ 1 day · F1 ≈ 3–4 days · F2 ≈ 2–3 days · F3 ≈ 3–4 days.

### Shared testing plan

| Level | Tool | What |
|---|---|---|
| Unit | `flutter test` | Validators, entity ↔ map conversion, status calculation (F3), totals (F2), error mapping |
| Controller | `flutter test` + in-memory fake repositories | Loading/empty/error states, double-submit guard, delete flows |
| Widget | `pumpCarCareApp` | Forms, validation while typing (same pattern as §1 #2), RTL/LTR, Light/Dark, 3 phone sizes, 2× text, a11y guidelines |
| Integration | `integration_test` against Auth + Firestore emulators | End-to-end create → list → edit → delete; data survives restart; second account cannot see first account's data |
| Rules | Firestore Emulator (manual scripted checks; no new npm dependency unless approved) | Owner can read/write; other user and signed-out denied |
| Manual | Android emulator | Visual check EN/HE × Light/Dark, airplane mode, TalkBack spot check |

### Definition of Done (applies to every feature)

1. All Must requirements of the PRD implemented; Should items implemented or explicitly deferred in the PRD.
2. `flutter analyze` – no issues. `flutter test` – all pass. New logic has unit tests; every screen has widget tests.
3. Integration test for the main flow passes against the emulators.
4. Hebrew and English strings complete (no hard-coded text); RTL/LTR, Light/Dark and small-phone/2× text checked by tests and on the emulator.
5. Owner-only Firestore access verified on the emulator.
6. No regression in authentication tests; network error mapping untouched.
7. Screenshots in `docs/evidence/`; PRD status updated from "Planned" to "Implemented" with the verification table.
8. Reviewed and committed **by Selen** (Claude does not commit or push).

## 6. Exact next steps

1. Review and test the four Phase 1 fixes on your device (sign-in screen in English needs a signed-out app: `adb shell pm clear com.carcare.car_care`), then commit them.
2. Answer OQ-S1 … OQ-S6 (§4).
3. Review the three PRDs; adjust fields, scope or priorities.
4. Approve start of **T0.1–T0.3** + **Feature F1**.
5. After F1 is merged: deploy rules (OQ-S5), then F2, then F3.

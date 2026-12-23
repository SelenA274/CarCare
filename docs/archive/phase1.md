# CarCare – Phase 1 (Milestone 1: Setup) – Implementation Record

> **Historical document (12/12/2026).** Kept unchanged below as the Milestone 1
> record. Several statements are no longer current: sign-out, language
> selection, Firestore data and AI now exist; the reset dialog is now a screen;
> KI-1 and KI-2 are fixed; `firestore.rules` no longer denies everything.
> Current documents: [architecture/account-and-settings.md](../architecture/account-and-settings.md),
> [architecture/architecture.md](../architecture/architecture.md), [README.md](../README.md).

Source of truth: **CarCare PRD v1.1 (final)**. This document records what
Phase 1 implements, how each requirement is traced and verified, the
decisions taken, and the known limitations.

**Milestone 1 (PRD §15):** Firebase setup, Flutter skeleton, navigation,
Hebrew/English localization, registration and sign-in.
**Deliverable:** working app skeleton; SCR-01.
**Exit condition:** a user can register and sign in in the development
environment.

---

## 1. Scope

### Implemented

| Area | PRD reference |
|---|---|
| Registration with email and password | FR-001, US-01 AC-1, AC-2 |
| Sign-in with a generic error message | FR-002, US-01 AC-3 |
| Password reset request with a neutral confirmation | FR-003, US-01 AC-4 (AC-5: see §5) |
| Network error handling | FR-032, US-01 AC-6, NFR-11 (message part) |
| SCR-01 Sign in / Register, following wireframe W-01 | §10, W-01 |
| SCR-02 **empty state only**, "Add vehicle" shown but disabled | US-01 AC-1, decision D1 |
| Navigation: signed out → SCR-01, signed in → SCR-02 | §4, Figure 4 |
| Hebrew (RTL, default and fallback) and English (LTR) | NFR-17, §12, OQ-10 |
| Firestore rules in version control (deny all) | NFR-03 |

### Not implemented (deliberately)

| Item | Reason |
|---|---|
| Sign-out | FR-004 / SCR-13, Milestone 2 (decision D2) |
| Language selection UI | SCR-13, Milestone 2 (decision D3) |
| Vehicles, maintenance, expenses, fuel, reminders, dashboard content | Milestones 2–4 |
| AI assistant, invoice scanning, Gemini / Firebase AI Logic | Milestone 5; needs instructor approval (OQ-06) |
| Google / Apple sign-in | FR-034, Could / Future |
| Cloud Storage | Not needed in Phase 1; requires the Blaze plan (see §6) |
| Firestore reads and writes | No Phase 1 requirement stores data |
| NFR-11 15-second timeout | Still PROPOSED in the PRD; not applied |

---

## 2. Architecture

```
lib/
  main.dart                       Bootstrap: Firebase.initializeApp, dev-only switches
  app/
    app.dart                      MaterialApp: theme, locales (he default + fallback)
    auth_gate.dart                Navigation by authentication state
    theme.dart                    Monochrome Material 3 theme (W-01)
  l10n/                           app_he.arb (template), app_en.arb, generated code
  features/auth/
    domain/                       AuthRepository interface, AuthFailure, validators
    data/                         FirebaseAuthRepository + pure error-code mapper
    application/                  AuthFormController, PasswordResetController
    presentation/                 SCR-01 screen, reset dialog, fields, messages
  features/dashboard/presentation/  SCR-02 empty state
  shared/widgets/                 LoadingButton, MessageBanner
```

| Decision | Rationale |
|---|---|
| `AuthRepository` interface; all auth operations live in `FirebaseAuthRepository` (`main.dart` imports `firebase_auth` only to connect to the emulator in debug builds) | PRD §14 mitigation ("one Repository/Service layer"); lets tests use a fake instead of a mocking package |
| Pure `mapFirebaseAuthErrorCode` | The core of FR-001, FR-002, FR-003 and FR-032, unit-tested without Firebase |
| `ChangeNotifier` controllers, no state-management package | Two small forms don't justify a new dependency |
| Auth gate built on `authStateChanges()` instead of a router package | Only two top-level states; also restores a persisted session |
| `localeResolutionCallback` | gen-l10n sorts locales alphabetically (`en` first), so Flutter's default fallback would be English. PRD §12 requires Hebrew. Found by a test. |
| Email and password inputs are always LTR | Addresses and passwords are typed left-to-right, including in the Hebrew UI |

**Dependencies added:** `flutter_localizations` (SDK) and `intl` (required by
gen-l10n). Dev dependency: `integration_test` (SDK). `cloud_firestore` is kept
unused for Milestone 2 (decision D7).

---

## 3. Authentication behaviour

| Situation | Behaviour | Message location |
|---|---|---|
| Empty or invalid fields | Client validation; no request is sent | Next to the field |
| Registration with a password under 6 characters | Rejected on the client and by the server policy | Next to the field |
| Email already registered | `email-already-in-use` → message; Firebase guarantees a single account per email | Next to the email field |
| Wrong password, unknown account, disabled account | **One** generic message; account existence is never revealed | Banner |
| Reset for a known or unknown email | Same neutral confirmation in both cases | Dialog |
| No network | Network message; form contents kept; retry possible; no crash | Banner |
| Double tap on submit | Ignored while a request is in flight; button disabled with a spinner | — |
| Any unexpected error | Generic, retryable message; no internal details shown | Banner |

Passwords are passed directly to Firebase Authentication over TLS. They are
never stored, logged or written to Firestore.

The reset email is requested in the UI language (`FirebaseAuth.setLanguageCode`).

---

## 4. Firebase project verification (12/12/2026)

| Check | Method | Result |
|---|---|---|
| Password policy (D5) | `GET identitytoolkit v2/passwordPolicy` with the app's public API key | `minPasswordLength: 6`, `maxPasswordLength: 4096`, `enforcementState: ENFORCE`, no character-class rules. Matches the client rule. |
| Email enumeration protection | `accounts:createAuthUri` for a non-existent address | The response leaves out the `registered` field, which Firebase only does when protection is **enabled**. Recommendation: keep it enabled (Console → Authentication → Settings → User actions). The app never reveals account existence regardless. |
| Firebase initialisation and connectivity on Android | One-off smoke test on the Pixel_8 emulator against `carcare-f449a` (temporary file, deleted after the run; no account created) | Passed: generic sign-in error and neutral reset confirmation against the real project |

---

## 5. Decision D4 – expired or invalid reset link (US-01 AC-5)

Reset links open Firebase's hosted action page
(`carcare-f449a.firebaseapp.com/__/auth/action`).

**Manual verification (12/12/2026):** I opened the page with an invalid
`oobCode` and `lang=he`. Firebase uses the same "expired / already used" page
for invalid codes.
Screenshot: [evidence/d4-hosted-reset-invalid-link.jpg](../evidence/d4-hosted-reset-invalid-link.jpg)

The page showed:
> **Try resetting your password again** – Your request to reset your password
> has expired or the link has already been used

Findings:

- ✅ The message clearly says the link expired or was already used, and that
  the user should request a reset again.
- ✅ A new link can always be requested from SCR-01 → "Forgot password?". The
  in-app confirmation says so in both languages.
- ⚠️ **The page stayed in English even though `lang=he` was requested.** Users
  of the Hebrew UI see an English message.
- ⚠️ The page has no button back to the app.

**Status: the D4 condition is only partly met. Awaiting the team's decision**
(see the final report). Options: (a) accept and document; (b) set the
Console email-template language to Hebrew (affects the email; the effect on
the hosted page is unverified); (c) in-app handling of reset links, which
needs App Links and Hosting and is a scope expansion.

---

## 6. Security

- `firestore.rules` **denies all reads and writes**, matching the current
  Production-mode default. Each future collection must add an owner-only rule
  (PRD §11, NFR-03).
- **Not deployed.** Deployment needs separate approval:
  `firebase deploy --only firestore:rules` (free on the Spark plan).
- No paid services. No Blaze plan, no Cloud Storage, no Cloud Functions, no
  Gemini, no Google sign-in.
- **Cloud Storage limitation:** setting up Cloud Storage in this project
  requires upgrading to Blaze, which the team has declined. Phase 1 doesn't
  need it. It first matters for FR-008, FR-012 and FR-029 / NFR-16 in later
  milestones. That needs a team and instructor decision before then; no other
  provider has been substituted.
- `google-services.json` and `firebase_options.dart` contain Firebase **client**
  identifiers, which Firebase intends to be public. Optionally, restrict the API
  key to the Android and iOS apps in Google Cloud Console.
- **Debug-only Android change:** `android/app/src/debug/AndroidManifest.xml`
  and `res/xml/network_security_config.xml` allow cleartext HTTP **only** to
  `10.0.2.2`, `localhost` and `127.0.0.1`, so the app can reach the local Auth
  Emulator (Android blocks cleartext by default). I confirmed that the merged
  **release** manifest has no `networkSecurityConfig`. Gradle files, FlutterFire
  files and application identifiers are unchanged.

### Security review recommendations (not applied)

| # | Finding | Risk | Recommendation | When |
|---|---|---|---|---|
| S-1 | `android:allowBackup` isn't set, so it defaults to `true`. Android backups can include the app's cached Firebase session. | Low | Set `android:allowBackup="false"` (or backup rules that exclude the Firebase files) in the main manifest. | With team approval |
| S-2 | Registration answers "email already in use". Firebase's enumeration protection doesn't cover account creation. | Accepted | Required by US-01 AC-2. Firebase rate-limits registration. | Documented |
| S-3 | No sign-out, so the session stays on the device until the app's data is cleared. | Low on a personal phone | FR-004 in Milestone 2 (decision D2). | Milestone 2 |
| S-4 | The release build is signed with the debug key (Flutter template). | Low (no store release, OQ-03) | Add a real signing config if the app is ever distributed. | If needed |
| S-5 | The API key isn't restricted, and App Check isn't enabled. | Low (Firebase client keys are public by design) | Restrict the key to the Android package and SHA-1 and the iOS bundle ID in Google Cloud Console. Consider App Check together with AI Logic (OQ-06). | Console change; needs approval |
| S-6 | The live Firestore rules weren't read back from the server. | Low | Check in the Console that the live rules deny everything (Production mode). | Manual |

---

## 7. How to run

```bash
flutter pub get                 # also generates AppLocalizations
flutter test                    # unit, widget and localization tests

# Integration tests against the Firebase Auth Emulator
# (Firebase CLI and Java 11+ needed; verified with Java 21 and CLI 15.38.1)
firebase emulators:start --only auth --project carcare-f449a
flutter test integration_test -d <android-emulator-id>

# Run the app against the emulator (no real accounts are created)
flutter run --dart-define=USE_AUTH_EMULATOR=true
# Preview the English UI (development only; no language UI before SCR-13)
flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=CARCARE_LOCALE=en
```

- The `--dart-define` switches only take effect in debug builds.
- ⚠️ Without `USE_AUTH_EMULATOR=true` the app connects to the **real**
  `carcare-f449a` project, and registering there creates a real account.
- The emulator listens on `127.0.0.1:9099`. The Android emulator reaches it at
  `10.0.2.2`. Its accounts live in memory and are lost when it stops.
- To test sign-in again after registering (there is no sign-out until
  FR-004), clear the app's data with
  `adb shell pm clear com.carcare.car_care`. Deleting the emulator's accounts
  **does not** sign the app out, because the session is cached on the device.
- The integration tests in `auth_flow_test.dart` run **in file order**. Later
  tests reuse the account created by the AC-1 test. Run the whole file, not a
  single test.

---

## 8. Traceability and verification

| PRD requirement | Implementation | Test / verification | Result |
|---|---|---|---|
| Milestone 1: skeleton and navigation | `app.dart`, `auth_gate.dart` | `test/app/auth_gate_test.dart` | ✅ |
| §4: a signed-out visitor sees only SCR-01; a stream error never shows data | `auth_gate.dart` | `auth_gate_test.dart` | ✅ |
| FR-001 / AC-1: registration → SCR-02 empty state with "Add vehicle" | `register()`, `DashboardEmptyScreen` | `auth_screen_test.dart`; integration test AC-1 (emulator) | ✅ |
| FR-001 / AC-2: invalid password or taken email; no duplicate account | Validators; error mapper | Validator, mapper and widget tests; integration tests AC-2 (duplicate, server policy) | ✅ |
| FR-002 / AC-3: generic sign-in error | Mapper: 5 codes → `invalidCredentials` | Mapper and widget tests; integration test AC-3 (wrong password and unknown account show the same text); real-project smoke test | ✅ |
| FR-003 / AC-4: neutral reset confirmation | `ForgotPasswordDialog`; `user-not-found` → success | Dialog widget tests; integration test AC-4 (link only for the real account; same text for both); real-project smoke test | ✅ |
| FR-003 / AC-5: expired link | Firebase hosted page + "Forgot password?" | Manual check, §5 | ⚠️ Page shown in English; decision pending |
| FR-032 / AC-6: no network | `network` failure; form kept | Mapper, controller and widget tests (message, no crash, retry) | ✅ (simulated network failure; an airplane-mode run on a device is still to do) |
| NFR-04: no stored passwords | Firebase Auth only | Code review; no Firestore writes | ✅ |
| NFR-03: server-side authorisation | `firestore.rules` deny-all | Rules file reviewed | ✅ written · ⏸ not deployed |
| NFR-07: accessibility | Tooltips and labels, 48 dp targets, icon plus text on messages | `androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`, 2× font scale test | ✅ automated · TalkBack check still to do |
| NFR-09: no double submit | Controller guard; disabled button | Controller and widget tests | ✅ |
| NFR-10: errors next to the field | `forceErrorText` for email and password | Widget tests | ✅ |
| NFR-12: loading, success and error states | `LoadingButton`, `MessageBanner` | Widget tests | ✅ |
| NFR-17: he/en, RTL/LTR, no hardcoded strings | ARB files, generated `AppLocalizations` | `test/l10n/localization_test.dart` (matching keys, direction, label side, both languages) | ✅ |
| §12: Hebrew default and fallback | `defaultLocale`, `resolveLocale` | Localization test (unsupported `fr` → Hebrew) | ✅ |
| §12: iOS readiness | `CFBundleLocalizations` he/en in `Info.plist` | Static check only; no macOS available | ⚠️ not built |
| W-01 layout | `auth_screen.dart` | Widget test; screenshot on Android ([evidence/scr01-android-he.png](../evidence/scr01-android-he.png)); small-phone overflow probe (320×568 dp, he/en, text scale 1×, 1.3×, 2×) | ✅ with known issues KI-1 and KI-2 (§9) |

---

## 9. Known issues

Found during the post-implementation review (12/12/2026). Both were confirmed
with temporary probe tests (since deleted). **Not fixed yet**; fixing them is
waiting for team approval.

| ID | Issue | Effect | Proposed fix |
|---|---|---|---|
| KI-1 | Switching between Sign in and Register (tab or bottom link) **clears the typed email and password**. `Form.reset()` resets each field to its empty initial value. | Usability: the user has to retype. No security or data effect. | Clear only the validation messages, for example with a separate `Form` key per mode, and add a widget test that typed values survive a mode switch. |
| KI-2 | After a **field-level server error** (email already in use, invalid email, weak password), tapping submit again **without editing** sends no request, and the error message disappears with no feedback. The stale `forceErrorText` makes `validate()` fail. | Usability (NFR-12 feedback). Errors shown in the banner (network, generic sign-in error) retry correctly. | Clear the failure and rebuild before validating, or validate without `forceErrorText`, and add a widget test for resubmitting. |

## 10. Manual verification still required

| Item | Requirement | Status |
|---|---|---|
| Airplane mode during sign-in, registration and reset, on a device or emulator | FR-032, US-01 AC-6, NFR-11 | Not done (only simulated failures are covered) |
| A real reset email received and opened, Hebrew and English | FR-003, AC-4 | Not done (needs a team-owned test inbox) |
| Expired or used link on the hosted page | AC-5, D4 | Done for an invalid code (§5); page shown in English |
| TalkBack walkthrough of SCR-01 and SCR-02 | NFR-07 | Not done |
| English UI on a device (`CARCARE_LOCALE=en`) | NFR-17 | Not done (covered by widget tests) |
| Session restored after the app is closed and reopened | Auth gate, §4 | Not done on a device (covered with a fake) |
| iOS build and run | §12 | Not possible (no macOS) |
| Firestore rules in the Console show deny-all | NFR-03 | Not checked from here |

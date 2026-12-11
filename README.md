# CarCare 🚗

**Smart Car Management Mobile Application**

CarCare is a mobile application designed to help car owners manage their vehicles, track maintenance, monitor fuel consumption and expenses, and receive maintenance reminders.

## 🎯 Project Goals

- Organize vehicle information.
- Track maintenance history.
- Manage vehicle expenses.
- Monitor fuel consumption.
- Receive maintenance reminders.
- Explore AI-powered features in future development.

## 🛠️ Technologies

- Flutter
- Dart
- Firebase Authentication (email/password)
- Cloud Firestore (security rules only in Phase 1)

## 👥 Team Members

| Member | Responsibilities |
|---|---|
| Selen Amasha | Frontend and application development |
| Lana Safadi | Backend and database development |

## 📱 Project Status

**Phase 1 (Milestone 1 – Setup):** app skeleton, navigation, Hebrew/English
localization, registration, sign-in and password reset (SCR-01).

See [docs/phase1.md](docs/phase1.md) for scope, PRD traceability, verification
results and known limitations.

## 🚀 Getting Started

1. Clone the repository.
2. Open the project folder.
3. Install dependencies:

```bash
flutter pub get
```

4. Run the tests (unit, widget and localization tests; no Firebase needed):

```bash
flutter test
```

5. Run the application **against the local Firebase Auth Emulator**
   (recommended for development; no real accounts are created):

```bash
# Terminal 1 – needs the Firebase CLI and Java 11+
firebase emulators:start --only auth --project carcare-f449a

# Terminal 2 – Android emulator
flutter run --dart-define=USE_AUTH_EMULATOR=true
```

> ⚠️ A plain `flutter run` connects to the **real** Firebase project
> (`carcare-f449a`). Registering there creates a real account.

6. Run the integration tests (the Auth Emulator must be running):

```bash
flutter test integration_test -d <android-emulator-id>
```

Full details: [docs/phase1.md](docs/phase1.md#7-how-to-run).

## ✅ What Phase 1 includes

- SCR-01: sign in, registration and "Forgot password?" with email and password.
- Clear error messages. Sign-in errors never reveal whether an account exists.
  Network errors are shown without crashing.
- After registration or sign-in: the SCR-02 dashboard **empty state only**.
  The "Add vehicle" button is visible but **disabled** until Milestone 2.
- Hebrew (RTL, default) and English (LTR). There is no language selector
  yet; it arrives with the Settings screen (SCR-13).

## ⚠️ Current limitations

- **No sign-out yet** (FR-004, Milestone 2). To test sign-in again, clear the
  app's data: `adb shell pm clear com.carcare.car_care`.
- **The password-reset web page opened from the email is in English**, even
  when the app is in Hebrew. It's Firebase's hosted page, which states that
  the link has expired or was already used. A new link can be requested from
  "Forgot password?" in the app. A decision on this is pending.
- **Firestore rules** are in `firestore.rules` (deny all) but **not deployed**.
- **Cloud Storage is not set up.** It requires a paid Firebase plan, which the
  team has not enabled.
- **iOS is configured but not built or tested** (no macOS available).
- Known UI issues are listed in [docs/phase1.md](docs/phase1.md#9-known-issues).

## ⏭️ Deferred to later milestones (not implemented)

Vehicles, maintenance history, expenses, fuel tracking, reminders and
notifications, dashboard content, settings and profile, sign-out, account
deletion, the AI assistant and invoice scanning, and Google/Apple sign-in.

## 📌 Course

Smart Mobile App Development with AI  
Kinneret Academic College

---

*CarCare – Making car management easier.*
# CarCare environments

The same app code runs in two isolated environments. The **build flavor**
selects the environment; nothing else does, and there is no default.

| | QA (Test) | Production |
|---|---|---|
| Android flavor | `qa` | `prod` |
| Application id | `com.carcare.car_care.test` | `com.carcare.car_care` (unchanged) |
| Launcher name | CarCare TEST | car_care (unchanged) |
| Firebase project | `carcare-qa-1xr3y` (CarCare QA, Firestore `me-west1`) | `carcare-f449a` |
| Firebase config | `lib/firebase_options_qa.dart`, `android/app/src/qa/google-services.json` | `lib/firebase_options.dart`, `android/app/src/prod/google-services.json` |
| Supabase (photos) | the QA Supabase project | not designated yet: photos are unavailable, with a message |
| AI (Gemini via Firebase AI Logic) | `gemini-3.5-flash-lite`, App Check | off until set up (`aiModel: ''`); no scan entry point |
| Local emulators and AI simulator | allowed (debug builds) | refused |
| Data | synthetic only | real users |
| On screen | orange **TEST** ribbon | nothing extra |

QA and production are separate apps on a device, with separate sign-in and
data.

## Running

```
flutter run --flavor qa                    # QA, test projects
flutter run --flavor qa --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true --dart-define=USE_AI_SIMULATOR=true
                                           # QA against local emulators and a
                                           # simulated AI (nothing is sent)
flutter run --flavor qa --dart-define-from-file=config/qa.local.json
                                           # QA with REAL Gemini (debug):
                                           # App Check debug token, invoice
                                           # files kept on the device
flutter run --flavor prod                  # production (real data!)
```

`config/qa.local.json` is git-ignored and exists only on the developer's
machine:

```
{ "APP_CHECK_DEBUG_TOKEN": "<uuid registered in App Check>",
  "USE_DEVICE_FILE_STORE": "true" }
```

The token lets this debug build pass App Check in the QA project only;
never commit it. `USE_DEVICE_FILE_STORE` keeps invoice files in the app's
private folder until QA has a Supabase file service; like the emulator
switches it is refused in production and in release builds.

`.vscode/launch.json` has the same three configurations. Debug builds log
one line such as
`[CarCare][env] TEST (qa) · Firebase project <id> · auth server · data server · files configured`.

## Where the configuration lives

- `lib/app/environment/environments.dart` – the only place with project ids
  and Supabase URLs (public client values; **never secrets**).
- `lib/app/environment/environment_guard.dart` – startup checks.
- `lib/main.dart` – selects the environment from the flavor, checks it,
  then connects.
- `android/app/build.gradle.kts` – the `qa` and `prod` flavors.

Secrets are never in the app or the repository. The Supabase service key
exists only inside the Edge Function (provided by Supabase).

## Safety checks (fail closed)

The app shows a "CarCare can't start" screen and connects to nothing when:

- the build names no known flavor;
- the environment's Firebase project is not set up (QA: placeholder
  `firebase_options_qa.dart`, or empty `qaFirebaseProjectId`);
- the Firebase options or the native `google-services.json` belong to a
  different project than the environment expects;
- a QA build would use the production Firebase project or the production
  Supabase URL;
- emulators or the AI simulator are requested in production or in a
  release build;
- the file service URL is not HTTPS.

On Android, a `qa` build without `android/app/src/qa/google-services.json`
does not build at all (there is no shared default file to fall back to).
iOS has no flavors and only the production configuration.

## QA project status (14/12/2026)

Done from the CLI: project `carcare-qa-1xr3y` created; Android app
`com.carcare.car_care.test` registered with the debug-keystore SHA-1 and
SHA-256; `android/app/src/qa/google-services.json` and
`lib/firebase_options_qa.dart` generated; `qaFirebaseProjectId` set.

Console steps (see the F7/F8 setup notes): create Firestore (`me-west1`),
enable Email/Password, AI Logic with the Gemini Developer API, App Check
(Play Integrity + the debug token), then deploy the rules to QA. Supabase
QA is still to do.

## Setting up QA (once)

See the step-by-step guide given with the F1 verification; in short:

1. Firebase: create the QA project, enable Email/Password, register the
   Android app `com.carcare.car_care.test`, then in the repository root:
   `flutterfire configure --project=<QA id> --out=lib/firebase_options_qa.dart --platforms=android --android-package-name=com.carcare.car_care.test --android-out=android/app/src/qa/google-services.json`
   and set `qaFirebaseProjectId` in `environments.dart`.
2. Supabase: create the QA project, then (each step after approval) apply
   `supabase/storage_policies.sql` and `supabase/file_quota.sql`, deploy
   `carcare-files` with `FIREBASE_PROJECT_ID=<QA id>`, and set
   `qaSupabaseUrl` in `environments.dart`.
3. Deploy `firestore.rules` to the **QA** project only:
   `firebase deploy --only firestore:rules --project <QA id>`.

## Local emulators and automated tests

- Manual testing: `firebase emulators:start --only auth,firestore --project <QA id>`
  (ports 9099/8080) with the QA emulator configuration above.
- Destructive automated tests (rules tests, device integration tests) delete
  all emulator data, so they always run on a separate, self-stopping
  instance (`firebase.isolated.json`, ports 9199/8180) – see
  `docs/f1-my-garage.md` §6. Device integration tests use `--flavor prod`
  with emulators only (they never contact a real project) and install and
  then uninstall `com.carcare.car_care`.

## Deleting synthetic data (manual)

Always check the project name in the console header first (QA only).

- Firebase Console → QA project → Authentication: delete the test users.
  Firestore: delete `users/{uid}/vehicles`.
- Supabase Dashboard → QA project → Storage → `carcare-files`: delete the
  `users/{uid}` folder; then in the SQL editor
  `delete from public.carcare_file_objects where user_id = '<uid>';`
  `delete from public.carcare_file_usage where user_id = '<uid>';`
  so the user's quota matches the deleted files.

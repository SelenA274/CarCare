# CarCare environment

CarCare has **one environment**, shared by the whole team. There are no
build flavors and no separate QA or production builds.

| | |
|---|---|
| Firebase project | `carcare-f449a` (Authentication, Cloud Firestore) |
| Application id | `com.carcare.car_care` |
| Launcher name | CarCare (Android) |
| Firebase config | `lib/firebase_options.dart`, `android/app/google-services.json` (iOS: `firebase_options.dart`) |
| Supabase (photos, invoice files) | project `zcwzyydaknygvvddimeo` (`supabaseUrl` = `https://zcwzyydaknygvvddimeo.supabase.co`), Edge Function `carcare-files`, private bucket `carcare-files` |
| AI (Gemini via Firebase AI Logic + App Check) | enabled: `aiModel` = `gemini-3.5-flash-lite` (Gemini Developer API). App Check: debug provider in debug builds (token from `config/dev.local.json`), Play Integrity in release; **enforced** for Firebase AI Logic (15/12/2026) |
| Local emulators and AI simulator | optional, debug builds only |

Everyone works against the same Firebase project and the same data, so use
test accounts with synthetic data for testing.

## Running

```
flutter run                                # the shared environment
flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true --dart-define=USE_AI_SIMULATOR=true
                                           # optional: local emulators and a
                                           # simulated AI (nothing is sent)
flutter run --dart-define-from-file=config/dev.local.json
                                           # optional developer switches
```

The emulators are optional and need, in another terminal:
`firebase emulators:start --only auth,firestore --project carcare-f449a`
(ports 9099 and 8080; 8080 is the default Firestore port, because
`firebase.json` sets only the Authentication port). Nothing in the emulators reaches the real project.

`config/dev.local.json` is git-ignored (`/config/*.local.json`) and exists
only on the developer's machine, for example:

```
{ "APP_CHECK_DEBUG_TOKEN": "<uuid registered in App Check>",
  "USE_DEVICE_FILE_STORE": "true" }
```

Never commit an App Check debug token. `USE_DEVICE_FILE_STORE` keeps files
in the app's private folder instead of the Supabase file service, for
example with the local emulators (the file service accepts only real
Firebase sign-in, so emulator accounts cannot upload to it).

`.vscode/launch.json` has the same three configurations. Debug builds log
lines such as (never the token itself)
`[CarCare][env] App Check active · debug provider, token from local configuration`
`[CarCare][env] CarCare · Firebase project carcare-f449a · auth server · data server · files configured · ai gemini-3.5-flash-lite`.
Without `APP_CHECK_DEBUG_TOKEN` the App Check SDK generates a token and
prints it to logcat (`adb logcat -s DebugAppCheckProvider`); AI requests
from that run are only accepted once that token is registered.

## Where the configuration lives

- `lib/app/environment/environments.dart` – the only place with the
  Firebase project id, the Supabase URL and the AI model (public client
  values; **never secrets**).
- `lib/app/environment/environment_guard.dart` – startup checks.
- `lib/main.dart` – checks the configuration, then connects.
- `android/app/build.gradle.kts` – application id and launcher name.

Secrets are never in the app or the repository. The Supabase service key
exists only inside the Edge Function (provided by Supabase).

## Safety checks (fail closed)

The app shows a "CarCare can't start" screen and connects to nothing when:

- the Firebase project id is not set;
- the Firebase options or the native `google-services.json` belong to a
  different project than `carcare-f449a`;
- an emulator, the AI simulator or the device file store is requested in a
  release build (these switches work in debug builds only);
- the file service URL is not HTTPS.

## Setup status of the services

Any further change needs console work and the owner's approval; no new
Firebase or Supabase project and no Blaze plan are needed.

- **Supabase file storage:** done. `supabaseUrl` is set; the
  `carcare-files` Edge Function is deployed with
  `FIREBASE_PROJECT_ID=carcare-f449a`, and the bucket and quota SQL scripts
  were applied (`docs/f1-my-garage.md` §5). Vehicle photos were verified
  on an Android emulator; the remaining smoke tests are listed there.
- **Gemini:** Firebase AI Logic (Gemini Developer API) is set up in
  `carcare-f449a`, an Android App Check debug token is registered and
  `aiModel: defaultAiModel` is set. A real model request succeeded on an
  Android emulator on 15/12/2026 (`integration_test/gemini_smoke_test.dart`).
  App Check is enforced for Firebase AI Logic (15/12/2026; before that the
  console showed 1/1 request verified). A real invoice scan passed with enforcement on
  (`docs/f7-invoice-scanning.md` §5.1). Opt-in real-model tests:
  `integration_test/gemini_invoice_extraction_test.dart` (synthetic
  invoices, needs `config/dev.local.json`) and
  `integration_test/gemini_app_check_rejection_test.dart`
  (`docs/f7-invoice-scanning.md` §5). Still open: Play Integrity for
  release builds (`docs/f7-invoice-scanning.md` §6).
- **Android emulator DNS:** on 15/12/2026 the emulator lost name
  resolution twice ("Unable to resolve host …" in logcat) while the
  computer was online. The app then correctly reports "no connection". If
  it happens, cold-boot the emulator or start it with
  `-dns-server 8.8.8.8`.

## Automated tests

Destructive automated tests (rules tests, device integration tests) delete
all emulator data, so they always run on a separate, self-stopping
instance (`firebase.isolated.json`, ports 9199/8180). Commands and current
results: [README.md](README.md#tests).

The `integration_test/*_flow_test.dart` files use emulators only and
install and then uninstall `com.carcare.car_care`. The opt-in
`integration_test/gemini_*_test.dart` files contact the real Gemini
service, so do not run the whole `integration_test` folder when you want to
stay on the emulators. The smallest one sends one synthetic text request (no
user data, no Firestore access):

```
flutter test integration_test/gemini_smoke_test.dart -d <android-emulator-id> --dart-define-from-file=config/dev.local.json
```

## Deleting test data (manual)

The project is shared: delete only your own test accounts and their data.

- Firebase Console → `carcare-f449a` → Authentication: delete the test
  user; Firestore: delete `users/{uid}`.
- Supabase Dashboard → `zcwzyydaknygvvddimeo` → Storage →
  `carcare-files`: delete the `users/{uid}` folder; then in the SQL editor
  `delete from public.carcare_file_objects where user_id = '<uid>';`
  `delete from public.carcare_file_usage where user_id = '<uid>';`
  so the user's quota matches the deleted files.

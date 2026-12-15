# CarCare environment

CarCare has **one environment**, shared by the whole team. There are no
build flavors and no separate QA or production builds.

| | |
|---|---|
| Firebase project | `carcare-f449a` (Authentication, Cloud Firestore) |
| Application id | `com.carcare.car_care` |
| Launcher name | car_care |
| Firebase config | `lib/firebase_options.dart`, `android/app/google-services.json` (iOS: `firebase_options.dart`) |
| Supabase (photos, invoice files) | project `zcwzyydaknygvvddimeo` (`supabaseUrl` = `https://zcwzyydaknygvvddimeo.supabase.co`), Edge Function `carcare-files`, private bucket `carcare-files` |
| AI (Gemini via Firebase AI Logic + App Check) | disabled (`aiModel: ''`) until configured and verified; Invoice Scanning and the AI Assistant are then not offered |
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
(ports 9099/8080). Nothing in the emulators reaches the real project.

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
one line such as
`[CarCare][env] CarCare · Firebase project carcare-f449a · auth server · data server · files configured · ai NOT configured`.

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

## Enabling the parts that are still off

Each needs console work and the owner's approval; no new Firebase or
Supabase project and no Blaze plan are needed.

- **Supabase file storage:** done. `supabaseUrl` is set; the
  `carcare-files` Edge Function is deployed with
  `FIREBASE_PROJECT_ID=carcare-f449a`, and the bucket and quota SQL scripts
  were applied (`docs/f1-my-garage.md` §5). Vehicle photos were verified
  on an Android emulator; the remaining smoke tests are listed there.
- **Gemini:** enable Firebase AI Logic (Gemini Developer API) and App Check
  in `carcare-f449a` (`docs/f7-invoice-scanning.md` §6), then set
  `aiModel: defaultAiModel` in `environments.dart`.

## Automated tests

Destructive automated tests (rules tests, device integration tests) delete
all emulator data, so they always run on a separate, self-stopping
instance (`firebase.isolated.json`, ports 9199/8180) – see
`docs/f1-my-garage.md` §6. Device integration tests use emulators only
(they never contact the real project) and install and then uninstall
`com.carcare.car_care`.

## Deleting test data (manual)

The project is shared: delete only your own test accounts and their data.

- Firebase Console → `carcare-f449a` → Authentication: delete the test
  user; Firestore: delete `users/{uid}`.
- Supabase Dashboard → `zcwzyydaknygvvddimeo` → Storage →
  `carcare-files`: delete the `users/{uid}` folder; then in the SQL editor
  `delete from public.carcare_file_objects where user_id = '<uid>';`
  `delete from public.carcare_file_usage where user_id = '<uid>';`
  so the user's quota matches the deleted files.

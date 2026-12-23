# CarCare environment

CarCare has **one environment**, shared by the whole team. There are no
build flavors and no separate QA or production builds.

| | |
|---|---|
| Firebase project | `carcare-f449a` (Authentication, Cloud Firestore) |
| Application id | `com.carcare.car_care` |
| Launcher name | CarCare (Android) |
| Firebase config | `lib/firebase_options.dart`, `android/app/google-services.json` (iOS: `firebase_options.dart`) |
| Supabase (photos, attachments, invoice files) | project `zcwzyydaknygvvddimeo` (`supabaseUrl` = `https://zcwzyydaknygvvddimeo.supabase.co`), Edge Function `carcare-files`, private bucket `carcare-files` |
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
`firebase.json` sets only the Authentication port; checked 22/12/2026).
Nothing in the emulators reaches the real project. The emulator switches work
in debug builds only; on an Android emulator the app reaches the host at
`10.0.2.2`.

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
  values; **never secrets**). There are no `SUPABASE_*` dart-defines.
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

- **Supabase file storage:** done (see below). Vehicle photos were verified
  on an Android emulator; the remaining smoke tests are listed in step 6.
- **Gemini:** Firebase AI Logic (Gemini Developer API) is set up in
  `carcare-f449a`, an Android App Check debug token is registered and
  `aiModel: defaultAiModel` is set. A real model request succeeded on an
  Android emulator on 15/12/2026 (`integration_test/gemini_smoke_test.dart`).
  App Check is enforced for Firebase AI Logic (15/12/2026; before that the
  console showed 1/1 request verified). A real invoice scan passed with
  enforcement on ([INV §5.1](../features/INV-invoice-scanning.md#51-acceptance-test-01--real-gemini-invoice-scan-15122026)).
  Opt-in real-model tests:
  `integration_test/gemini_invoice_extraction_test.dart` (synthetic
  invoices, needs `config/dev.local.json`) and
  `integration_test/gemini_app_check_rejection_test.dart`
  ([INV §5](../features/INV-invoice-scanning.md#5-tests)). Still open: Play
  Integrity for release builds ([INV §6](../features/INV-invoice-scanning.md#6-setup-and-operations)).
- **Android emulator DNS:** on 15/12/2026 the emulator lost name
  resolution twice ("Unable to resolve host …" in logcat) while the
  computer was online. The app then correctly reports "no connection". If
  it happens, cold-boot the emulator or start it with
  `-dns-server 8.8.8.8`.

## Supabase file storage setup

The file service is described in
[architecture.md §8](architecture.md#8-files). The Supabase URL is public; no
service-role key, secret key or storage URL is in the app.

**Status:** steps 1–5 are done. `supabaseUrl` is set, the project is linked,
`storage_policies.sql` and `file_quota.sql` were run, the
`FIREBASE_PROJECT_ID=carcare-f449a` function secret is set, and
`carcare-files` is deployed. On an Android emulator signed in to
`carcare-f449a` with a test account, a vehicle photo was uploaded, shown and
replaced, and the old image was deleted. An invoice was also uploaded and shown
there on 15/12/2026 ([INV §5.1](../features/INV-invoice-scanning.md#51-acceptance-test-01--real-gemini-invoice-scan-15122026)).
**Not recorded yet:** the access checks at the end of step 3, and the other
smoke tests in step 6 (401 without a token, cleanup after deleting a vehicle,
10 MB files, quota).

If `supabaseUrl` were empty again, the vehicle form would show "Photos aren't
available in this version of the app because file storage isn't set up", and
vehicles could still be saved.

Steps for the project owner (each one only after approval; kept for reference
and for setting the project up again):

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

Local run of the function (optional, needs Docker and the Supabase CLI, neither
installed on the development machine used so far): `supabase start`, then
`supabase functions serve carcare-files --no-verify-jwt --env-file <file with FIREBASE_PROJECT_ID>`.
Tokens from the Firebase Auth Emulator are unsigned and are rejected by design,
so photos work only with real Firebase sign-in (a test account).

## Automated tests

Destructive automated tests (rules tests, device integration tests) delete
all emulator data, so they always run on a separate, self-stopping
instance (`firebase.isolated.json`, ports 9199/8180). Current results:
[README.md](../README.md#tests).

```
flutter test                                   # unit + widget (fakes)

# Firestore rules (DELETES emulator data, so it runs on a separate,
# self-stopping emulator instance: ports 8180/9199, firebase.isolated.json)
firebase emulators:exec --config firebase.isolated.json --project demo-carcare-isolated --only firestore "flutter test test_emulator"

# Device integration tests (also on the isolated instance). They install the
# app on the device, replacing an installed copy, and uninstall it afterwards.
# Run one *_flow_test.dart at a time.
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/vehicles_flow_test.dart -d <android-emulator-id>"

# Edge Function (Node 24 or later, no dependencies; test keys only)
node --test "supabase/functions/carcare-files/tests/*.test.ts"

# Dart client against the real function handler (local server, in-memory storage)
node supabase/functions/carcare-files/tests/local_server.ts 54329 > server.json   # keep running
CARCARE_CONTRACT="$(head -1 server.json)" flutter test test_contract

# Quota SQL: not part of the repository's tests (needs Postgres); it was
# checked once on PGlite (architecture.md §8.5).
```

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

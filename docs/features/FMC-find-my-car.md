# Find My Car (FMC)

| | |
|---|---|
| Feature ID | `FMC` |
| Status | ⏳ In development: location, domain, storage, rules, controller, reminder, the Home entry, FMC-SCR-01, the app wiring and account deletion are in place (§3, §4); device checks, the language review and deploying the rules remain |
| Feature PRD | `CarCare_PRD_FindMyCar_v1.0.docx` (1.0, 27/12/2026), based on main PRD V1.3 |
| Main PRD V1.3 | §12 (location; notifications), FR-005, FR-024, FR-032, FR-033, SCR-02, NFR-01, NFR-03, NFR-05, NFR-07, NFR-09 – NFR-12, NFR-17 |
| Responsible | Lana Safadi (development, Sprint 02 allocation of 29/12/2026). The PRD title page names Selen Amasha, who wrote the PRD |
| Code | `lib/shared/location/`, `lib/features/find_my_car/` (domain, data and application so far) |
| Last checked | 29/12/2026, branch `feature/find-my-car` |

Status legend: [README.md](../README.md#status-legend).

## 1. Scope

**Included:** a "Parked here" button on Home that saves the current location
in the account, an optional note (up to 100 characters), end time and
reminder before it, a note-only parking when there is no location, the "Car
parked" card on Home, a screen with a map, the straight-line distance and
walking navigation in Google Maps, "Found" and "Parked somewhere new".

**Not included:** offline use, saving the parking automatically, a history of
parkings, a photo of the spot, the cost of parking or paying for it, a
separate spot per vehicle, sharing the spot, and walking directions inside
CarCare.

**Depends on:** the account (FR-001, FR-002), an active vehicle for the
button (GAR, FR-006) and the local notifications of Service Reminders
(FR-021). One parking spot per account, whatever the number of vehicles.

## 2. Screens

| Screen | File |
|---|---|
| SCR-02 Home: "Parked here" button and "Car parked" card | `presentation/parking_home_entry.dart` in `dashboard_screen.dart`, below the refuel / charge buttons; the location and note sheet: `presentation/parking_location_sheet.dart`. In the app |
| FMC-SCR-01 Where I parked | `presentation/parking_details_screen.dart` with the map in `parking_map.dart` and the editing sheet in `parking_edit_sheet.dart`; the countdown and the action buttons shared with Home are in `parking_widgets.dart`. Opened from Home and from the parking reminder notification |

Opened from Home only ([navigation.md](../architecture/navigation.md)), and
from the parking reminder notification.

## 3. Implementation

Done so far (29/12/2026):

- **Precise location.** `DeviceLocation.currentPrecise()` in
  `lib/shared/location/device_location.dart` reads the location with the best
  accuracy and returns it with the accuracy the device reports, in metres
  (`LocationFix`). The limit is 15 s (`locationReadTimeout`); after it, or on
  any failure, it throws `LocationUnavailableException`. The limit is also
  applied around the plugin call, so a location service that stops answering
  cannot keep the user waiting. When the user allowed only an approximate
  location, that location comes back with its larger accuracy, so FMC-FR-03
  ("location is approximate") can be shown.
- **Garage Finder is unchanged.** `DeviceLocation.current()` still reads an
  approximate location with low accuracy (GRF D1).
- **Permissions.** Location while the app is in use only; no background
  location. Android declares `ACCESS_FINE_LOCATION` next to the existing
  `ACCESS_COARSE_LOCATION`. The iOS text (`NSLocationWhenInUseUsageDescription`)
  now names both uses: nearest garages and the parking spot.
- **Map packages.** `flutter_map` 8.4 (OpenStreetMap tiles; the credit
  "© OpenStreetMap contributors" is required on the map) and `latlong2` 0.10
  (its coordinate type). Not used in the code yet.
- **Domain** (`lib/features/find_my_car/domain/`). `ParkingSpot` (the §9.1
  entity: saved at, optional location and accuracy, note, end time and
  reminder; approximate above 50 m, time left, ended, reminder time; a
  note-only spot cannot delete its note). `ParkingReminder` (5, 10, 15 or 30
  minutes; 15 preselected while still ahead; only reminders still ahead are
  offered). `ParkingValidators`: `stored` holds for every spot and has no
  clock, so an ended spot stays valid until "Found"; `save` adds the time
  rules only for an end time or reminder that was newly selected.
  `ParkingRepository`: watch, save a new spot, edit, delete. A note is
  counted after trimming in UTF-16 code units, as the rules count it
  (`TextLimit`, shared with the other features): a Hebrew letter counts 1,
  most emoji 2.
- **Storage** (`lib/features/find_my_car/data/firestore_parking_repository.dart`).
  `FirestoreParkingRepository` follows the other repositories: every write
  first reads the spot from the server (offline this fails at once, so
  nothing is queued), then runs in a transaction (never queued offline;
  one attempt, no hidden retries), all within 15 s
  (`serverConfirmationTimeout`). Success is returned only after the server
  confirmed; a timeout or any failure is a `DataException`.
  - A new or replacing spot is one `set` of the single document with the
    server's time, so a double tap gives one spot and the earlier spot
    stays until the new one is saved (FMC-FR-02, FR-13).
  - An edit writes only the note, end time and reminder, keeping the time
    saved; it fails with `notFound` when the spot is no longer the one
    saved at that time (found or replaced on another device).
  - Removing with a time saved keeps a newer spot; removing a spot that is
    already gone succeeds.
  - `watchSpot` emits only what the server confirmed: cached data is never
    shown. With no server answer within 15 s (at the start or after the
    connection is lost) it reports a network failure once and keeps
    listening (FMC-FR-11).

- **Controller** (`application/parking_controller.dart`). `ParkingController`
  follows the server's spot (never sets it locally) and runs the location
  flow: explain → system question → blocked / location off (settings, note
  only) → reading for up to 15 s → located or timed out (retry, note only).
  It saves (`saveHere`, `saveNoteOnly`; also "Parked somewhere new"), edits,
  and removes ("Found"), one change at a time (a second tap returns
  `busy`). Invalid input is never sent. A failed change keeps its input
  (`failedInput`, `retry`). A change that failed without the server's answer
  is kept as uncertain: when the server's data shows it, it counts as saved
  (`confirmedLate`), and a retry first checks the server's data, so nothing
  is sent twice and success is never reported without the server.
- **Reminder** (`application/parking_notifications.dart`). Uses the existing
  `ReminderNotifier` with the reserved id `ParkingNotification.id` (-7001),
  outside the service reminders (0 and up) and the debug test ids (the debug
  "clear" now leaves it alone). One notification, `minutes` before the end
  time, payload `parking/{uid}` (no location, no note). It is scheduled only
  on the device where the end time or reminder was chosen: that device keeps
  an account-scoped marker (`LocalParkingReminderMarkers`: time saved, end
  time, minutes). Every spot the server confirms is checked against the
  marker, so a change, replacement or "Found" on any device cancels an
  outdated reminder, and signing in again on the same device restores it
  while it is still ahead. A reminder that is already due (shown, or about
  to be shown by a late alarm) stays when the same spot is confirmed again
  unchanged, e.g. when the app returns from the background. Editing only the note keeps the reminder where it
  was. Without notification permission the end time is still saved and the
  result says the reminder will not be shown (`ParkingReminderDelivery`).

- **Home** (`presentation/parking_home_entry.dart`, `parking_location_sheet.dart`).
  `DashboardScreen` takes an optional `ParkingController` and
  `onOpenParking`; without them Home is unchanged.
  - "Parked here" (primary button) below the refuel / charge buttons, only
    with an active vehicle and no spot (FMC-FR-01). It waits (disabled,
    progress with a screen-reader label) while the spot loads, the location
    is read and the spot is saved. A second tap does nothing.
  - Location read at once: saved and `onOpenParking(justSaved: true)` is
    called; FMC-SCR-01 then shows "Parking saved" (Home shows it only
    without `onOpenParking`). Otherwise a sheet: the explanation before the
    system's question; declined or turned off (settings); no location in
    15 s (retry). Each also offers a note-only save; an empty note is not
    saved, and no more than 100 units can be entered (D10).
  - A failed save shows the reason and "Try again"; nothing is shown as
    saved, and a note typed in the sheet stays, also after closing and
    opening it again (FMC-AC-18). A save that reached the server late is
    announced.
  - "Car parked" card from the server's data only: the note, a live
    countdown ("1:24:37 left"; in words from a day up) with the end time
    ("Until 17:30", the date when on another day) and a bar of the time
    remaining since the spot was saved, or "Parking time has ended" with an
    icon and the end time; without an end time, the time saved. It stays
    without an active vehicle (FMC §6.4). One merged item for screen
    readers, which get the time in words ("1 h 25 min left"); tapping calls
    `onOpenParking(justSaved: false)`.
  - On the card, walking directions (only with a location) and "Found", the
    same `LinkOpener` route and `ParkingController.found()` as FMC-SCR-01.
    "Found" asks first (`confirmParkingFound`, D12). A failure is shown on
    the card.
  - Without the server's data: a message and "Try again", never cached data
    (FMC-FR-11).
  - Strings: `parking…` keys in Hebrew and English.

- **Note limit** (`lib/shared/formatting/stored_length_formatter.dart`).
  `StoredLengthLimitFormatter` keeps a field within a limit counted as the
  rules count it (`TextLimit.storedLength`, UTF-16 code units of the trimmed
  text). Typing past it is not accepted; pasted text is cut only between
  characters as the user sees them, so an emoji, a flag or a ZWJ sequence
  is never split. Used by both note fields (FMC-AC-08).

- **FMC-SCR-01** (`presentation/parking_details_screen.dart`,
  `parking_map.dart`). `ParkingDetailsScreen` takes the `ParkingController`,
  a `DeviceLocation` and a `LinkOpener` (`ParkingDetailsScreen.route`).
  - Only the server's data: loading (labelled progress), a message and
    "Try again" without the server (FMC-FR-11), or "no longer saved" after
    "Found" elsewhere.
  - With a location: an interactive OpenStreetMap (`flutter_map`, no
    rotation) framing the car and the user, the credit always visible, a
    screen-reader label for the map and each marker. A small legend under
    the map names the markers ("Your location", shown only when it is on the
    map, and "Parked car"); screen readers skip it, because the markers
    already carry those labels. Each block of the screen (messages, the
    distance, the note field, the end time, the reminder) is its own
    screen-reader item, so a field is never read with its neighbours. The user's own
    location is read separately with the precise reading, only for a spot
    with a location, and never shown unless read: otherwise the reason
    (not asked yet with "Allow", declined or turned off with settings,
    re-checked on return; no answer in 15 s with "Try again"). The
    straight-line distance in metres, or in km with one decimal from
    1,000 m. The approximate warning when the accuracy is worse than 50 m.
    "Walking directions" opens Google Maps (`/maps/dir/?api=1`,
    `travelmode=walking`) through `LinkOpener` (the app, else the browser);
    offline or failed shows a message.
  - Note-only spot: no map, distance, directions or location reading
    (FMC-AC-16).
  - Layout: the map takes 45% of the height below the app bar, then one
    card with the note, the time saved, the live countdown and its bar (or
    "Parking time has ended"), the distance, the end time and the time of
    the reminder. Below it "Walking directions" (primary), "Found" and
    "Parked somewhere new" (secondary). It fits a 390 x 844 phone without
    scrolling. The car is a blue badge with a car, the user a navy dot.
  - Editing, in a bottom sheet opened with the pencil (`ParkingEditSheet`).
    The input is a `ParkingEditDraft` owned by the screen, so closing the
    sheet keeps it. The sheet closes once the server confirmed. The note (limit as above), the end time (time and date
    pickers, keyboard closed first; removable), and the reminder (none, 5,
    10, 15, 30 min). 15 is preselected when an end time is first set and
    still ahead (D4); options already due are disabled with a hint
    (FMC-FR-06). Notification permission is asked in context, only when a
    reminder is newly chosen and never asked before. "Save changes" is
    enabled only with a change; the result: saved, field errors, the
    failure with the input kept (FMC-AC-18), or a note that the reminder
    won't be shown. A change from another device refills the form only
    when the user has not changed it, or when the spot was replaced.
  - "Found": a confirmation, then the spot and its reminder are removed and
    the screen closes (FMC-FR-12). A spot saved on another device while the
    question is open is not removed.
  - "Changes saved" is a small pill under the title for 2 s
    (`ParkingSuccessPill`), laid over the page's top edge without moving it.
    Other messages are shown in the app bar's row next to the back button,
    never over the map, the details or the buttons. A longer one moves the
    page down while it is shown.
  - "Parked somewhere new": a confirmation, then the location here (or the
    location sheet with its note-only save); the current spot is kept if
    that fails (FMC-FR-13).
  - Every action waits while another runs; a second tap does nothing.
  - Neither the location nor the note is logged.
  - When map tiles can't load (offline, or the tile server refuses them), a
    message under the map says that the car's position and walking
    directions still work.

- **In the app** (`lib/app/shell/main_shell.dart`, `main.dart`).
  `GarageServices.findMyCar` (`FindMyCarServices`: the Firestore repository
  and the device's reminder markers) is created once in `main.dart`, with
  the same Firebase project and Firestore settings as every other
  repository; the location and links come from Garage Finder. `null` in a
  build without it (tests): Home is then unchanged.
  - `MainShell` creates one `ParkingController` (and `ParkingNotifications`
    when the build has notifications) per signed-in account: the shell is
    rebuilt for another account, so nothing carries over. Its first server
    data also restores the reminder chosen on this device (FMC-FR-14).
  - Home's button and card open FMC-SCR-01; it is never open twice.
  - The parking reminder notification opens FMC-SCR-01 from any page,
    whether the app was in the foreground, in the background (both through
    the notifier's taps) or started by the tap (the launch payload). The
    payload's account must be the signed-in one; another account's or a
    malformed payload opens nothing. Service reminder payloads are routed
    as before.
  - Sign-out: the signed-in screens close and every notification is
    cancelled (existing); `ParkingNotifications.close()` makes sure nothing
    already queued schedules the reminder again. The marker stays, so the
    same account signing in again on this device gets its reminder back.
  - A reminder the plugin was still scheduling when the session stopped
    is cancelled again right after, so the sign-out's "cancel all" cannot
    be undone by it (REM-FR-11).
  - The notification texts are in the app's language and contain neither
    the location nor the note.

## 4. Data and security rules

`users/{uid}/parking/current`: one document per account, not under a
vehicle. Every field is always written (null when not set):

| Field | Type | Rule (domain and `firestore.rules`) |
|---|---|---|
| `ownerId` | string | The signed-in uid (the path's uid) |
| `savedAt` | timestamp | Server time on a new or replacing spot; unchanged by an edit |
| `latitude`, `longitude` | number | Both or neither; -90…90 and -180…180; none for a note-only spot |
| `accuracyMeters` | number | Over 0 and at most 100,000 (technical bound); only with a location |
| `note` | string | Up to 100 UTF-16 code units, not blank; required without a location |
| `endTime` | timestamp | When newly set: after the server's time |
| `reminderMinutes` | int | 5, 10, 15 or 30; only with an end time; when newly set: still ahead |

The rules allow only the id `current`, only the owner (read, create,
update, delete), and no other fields. An edit may change only `note`,
`endTime` and `reminderMinutes`. An end time or reminder kept unchanged is
not checked against the clock, so a spot whose time ended stays readable
and editable until "Found" (D3).

The PRD (§9.1) defines it as:

| Field | Required | Rule |
|---|---|---|
| Owner | Yes | The signed-in user |
| Saved at | Yes | Set automatically |
| Latitude and longitude | No | Both or neither; none for a note-only parking |
| Accuracy | No | Metres; only with a location |
| Note | No | Up to 100 characters; required without a location |
| End time | No | In the future |
| Minutes before the end | No | 5, 10, 15 or 30; default 15; only with an end time |

Only the owner may read and change it (FMC-FR-14); it is deleted with the
account (FMC-FR-15, see below). The
location and the note are never logged or sent to analytics (FMC-NFR-05):
failures log only the operation and the error code. The rules are tested on
the local emulator only and are not deployed.

### Account deletion (FMC-FR-15)

`application/parking_account_cleanup.dart`, called by the existing
`AccountDeletionController` ([account-and-settings.md §3](../architecture/account-and-settings.md#3-account-deletion)):

1. After the password is confirmed, the session's `ParkingController` and
   `ParkingNotifications` are suspended: no save, edit, removal or reminder
   starts, and a change already running finishes first (and is then
   deleted).
2. After the vehicles, right before the account: the spot is deleted
   without a time-saved condition (a newer spot from another device goes
   too), then its reminder is cancelled and this device's marker cleared.
   A failure to clear the marker is reported, not ignored.
3. Any failure: the account stays, the failure is shown, and the session is
   resumed (changes possible, the reminder kept in step again).

Vehicles never take the spot with them: archiving or deleting one leaves
it (tested in the app, in the deletion flow and in the rules).

## 5. Tests

| File | Covers |
|---|---|
| `test/shared/location_test.dart` | The approximate reading keeps its settings; the precise reading asks for the best accuracy, returns the accuracy, treats a missing one as none, and stops after the limit even when the plugin never answers |
| `test/helpers/fake_garage_finder.dart` | `FakeDeviceLocation` also answers precise readings (accuracy can be set) |
| `test/features/find_my_car/parking_domain_test.dart` | The model, the reminder options and default, every field rule at its boundaries (latitude/longitude, accuracy, 100/101 units in English, Hebrew and emoji, end time and reminder exactly now), invalid combinations, and editing an ended spot (FMC-AC-06, 08, 10, 14) |
| `test/features/find_my_car/parking_repository_test.dart` | Mapping both ways (nulls written, invalid documents not read, an ended spot read), the checks before an edit or removal, the server-only stream (cache never shown, network after the limit, recovery), and the 15 s limit (a write never confirmed fails as network, never as success; offline and rejected writes) |
| `test/features/find_my_car/parking_notifications_test.dart` | The reserved id against reminder and debug ids, the payload, the marker, and the reminder: each option, replaced not added, nothing on another device, cancelled after a change, replacement or Found elsewhere, past reminders, permission denied, restored after sign-in on the same device, nothing for another account, no location or note in payload and texts, a failing plugin |
| `test/features/find_my_car/parking_controller_test.dart` | Every location state and the 15 s limit, saving with the server as the only source, note only, invalid input, double taps, offline and rejected writes with input kept, late commits confirmed and never re-sent, replacing, editing (where the reminder goes), Found, same-device behaviour across sign-out and accounts |
| `test/features/find_my_car/parking_home_test.dart` | Home: the button and its conditions (active, archived or no vehicle; loading), saving and its confirmation from the server, double tap, offline and late saves, the sheet (explanation, declined, location off, timeout, note required, no more than 100), the note kept after a failure, the card (note, time left, ended, without a vehicle, found elsewhere), offline viewing, and RTL/LTR, light/dark with the tap-target, label and contrast guidelines |
| `test/features/find_my_car/parking_details_test.dart` | FMC-SCR-01: loading, offline viewing and retry, found elsewhere, the confirmation after saving; the map, both markers, the credit, metres and km; every state of the user's location (never invented, settings, return from settings, timeout); the approximate warning at 50 / 80 m and unknown; the note-only spot; walking directions (URL, offline, failed); time saved, time left, ended; editing the note (100 units, emoji not split, required without a location, offline with input kept, changes from another device, replaced elsewhere), the end time with the 15-minute default and its scheduled reminder, disabled options, permission denied, removing the end time, busy states; Found (reminder cancelled, offline, double tap); Parked somewhere new (cancel, confirm, the sheet, offline); RTL/LTR, light/dark with the tap-target, label and contrast guidelines, marker labels |
| `test/features/find_my_car/parking_widgets_test.dart` | The countdown's format, the part of the time remaining, and the tick each second until the time has ended |
| `test/features/find_my_car/parking_app_test.dart` | The running app: one controller per account, "Parked here" opening FMC-SCR-01 with its confirmation, the card opening it once on a double tap, Found back to Home, Find My Car only on Home, a build without it; the notification in the foreground/background and at a cold start (also before the spot loaded), repeated taps, from another page, another account's or malformed payloads, a spot already found; service reminder routing and Garage Finder unchanged; the reminder restored at sign-in, sign-out (screen closed, reminder cancelled and not scheduled again, marker kept, restored after signing in again), another account |
| `test/features/find_my_car/parking_account_deletion_test.dart` | Account deletion: the order (spot after the vehicles, before the account), no spot or a newer spot, without the session, a running save finished then deleted, no change or reminder while it runs, wrong password, the spot or the marker failing, the account failing (session resumed), vehicles leaving the spot; in `parking_app_test.dart` the same through the settings screen |
| `test/shared/stored_length_formatter_test.dart` | The note limit: typing and pasting at the limit, in the middle, Hebrew, emoji, skin tones, ZWJ families and flags never split, deleting, replacing a selection, spaces |
| `test_emulator/firestore_rules_test.dart`, group "Find My Car" | Owner only, signed-out visitors, the single id, replacing (a rejected replacement keeps the spot), server time, every field and boundary, notes in English, Hebrew and emoji with the same cases as the domain, end time and reminder, edits (time saved and location fixed, note-only keeps a note), an ended spot, removal |

On 29/12/2026 (step 10): `flutter analyze` clean; full `flutter test`
1,486 passed (264 Find My Car, including the note limit); `flutter build
apk --debug` succeeded; the rules tests on the isolated emulator
(`demo-carcare-isolated`) 130 passed, including Find My Car.

On Android (Pixel_8 emulator, Android 17), 29/12/2026: the flow test below
passed, 3 of 3 (about 45 s).

After the device checks and their fixes (29/12/2026): `flutter analyze` no
issues; full `flutter test` 1,499 passed (Find My Car 267 at the time of the
fixes); the Android flow test on Pixel_8 3 of 3 passed; the rules tests on
the isolated emulator 130 passed. The manual results are in the table below.

### 5.1 End-to-end on Android

**Automated, against the isolated local emulators**
(`integration_test/find_my_car_flow_test.dart`): the real
`FirestoreParkingRepository` and the real `firestore.rules` in the app on
an Android emulator. It covers saving, editing with a reminder (the server's
time saved kept), the 100-character limit, walking directions, the card,
Found, offline with nothing queued, a note-only spot, replacing, another
account refused, vehicles leaving the spot, and account deletion. The
location, the notifications and the link opener are fakes there.

```
flutter emulators --launch Pixel_8
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter test integration_test/find_my_car_flow_test.dart -d <android-emulator-id>"
```

The run deletes all data of the isolated instance only (ports 9199/8180),
never the shared project. It installs `com.carcare.car_care` on the
emulator, replacing an installed copy, and uninstalls it afterwards.
`flutter drive` can leave `com.carcare.car_care.test` installed; remove it
with `adb uninstall com.carcare.car_care.test`.

Screenshots of Home, the card and FMC-SCR-01 (written to the git-ignored
`build/screenshots/`):

```
firebase emulators:exec --config firebase.isolated.json --project carcare-f449a --only auth,firestore "flutter drive --driver=test_driver/integration_test.dart --target=integration_test/find_my_car_flow_test.dart --dart-define=FMC_SCREENSHOTS=true -d <android-emulator-id>"
```

At each sign-out in the run the log shows `watch failed: permission-denied`
for every feature's open watch. That is the app's existing sign-out order
(the watches end just before the screen is replaced), not a test failure.

**Manual, on the local emulators** (nothing reaches `carcare-f449a`):
`firebase emulators:start --only auth,firestore --project carcare-f449a`,
then `flutter run --dart-define=USE_AUTH_EMULATOR=true --dart-define=USE_FIRESTORE_EMULATOR=true`
with a test account created in the app. Set the emulator's location in its
Extended controls (Location) or with `adb emu geo fix <longitude> <latitude>`.
Map tiles come from OpenStreetMap, so the emulator needs internet.

Results of 29/12/2026, Pixel_8 emulator (Android 17, Google Play image),
debug APK built with `--dart-define=USE_AUTH_EMULATOR=true
--dart-define=USE_FIRESTORE_EMULATOR=true` (the app's log confirmed "auth
LOCAL emulator · data LOCAL emulator"), fake accounts `fmc.device1@` and
`fmc.device2@example.com` on the local emulators only. Real Android
permission dialogs, real scheduled local notifications, real Google Maps and
Chrome. Evidence: screenshots in the git-ignored `build/screenshots/device/`
(named after the check, e.g. `c08h_tap_background.png`). Emulator clock
times are shown; up to check 12 the emulator's clock ran about 1.5 h behind
real time, which does not affect the results.

| # | Check | Covers | Result | Evidence |
|---|---|---|---|---|
| 1 | First "Parked here": the explanation, then the system dialog; allow: saved, FMC-SCR-01 opens with "Parking saved" | AC-03, §6.1 | Passed (the "Parking saved" message was seen in the flow-test screenshots, not captured on this run) | c01a, c01b, c01f |
| 2 | Decline, and "Don't allow" again: explanation, settings link, note-only save; empty note refused | AC-06 | Passed; no second system prompt is pushed | c02a – c02c |
| 3 | Location off in quick settings: the "turned off" message and settings | FR-04 | Passed | c03, c03b |
| 4 | No fix (location set to none, or indoors): after 15 s retry or note only | AC-07 | Passed (17 s measured including overhead) | c04 |
| 5 | Approximate only (Android 12+ "Approximate"): the approximate line under the map | AC-05 | Not Tested: the emulator's network location gives no fix with approximate access only. Covered by widget tests | c05a, c05b (the choice only) |
| 6 | Map: tiles, credit, both markers, distance in m and km, pan and zoom; offline: the "map couldn't load" message | AC-15, §9.2 | Passed, with the legend | c01f, c06a – c06d |
| 7 | "Walking directions" with Google Maps installed (walking mode) and without it (browser) | AC-17, AC-28 | Passed: Maps in Walk; with Maps disabled, Chrome with walking selected | c07d, c07e |
| 8 | End time 2–3 minutes ahead with a 5-minute option disabled, then the reminder fires once; tap it with the app in the foreground, in the background and closed | AC-09, FR-06 | Foreground Passed; background Failed (bug 1 below), fixed, then Passed; closed Passed. Texts "Parking time is almost up" / "Your parking ends in 5 minutes.", private visibility, no location or note | c08a – c08i |
| 9 | Change, then remove, the reminder: the old one does not fire | AC-11 | Passed | c09a |
| 10 | Notifications declined: the end time is saved and the explanation shown | AC-12 | Passed: revoked in settings (c10a), and the real system dialog answered "Don't allow" after clearing the app's data: end time 20:40 and the 5-minute choice saved on the server, the notice shown, no alarm | c10a, c10b, c10c |
| 11 | Reminder set, airplane mode: it still fires | AC-26 | Passed | c11 |
| 12 | Reminder set, restart the emulator: it still fires | §6.4 | Passed: reminder due 20:15, rebooted at 20:11, the alarm was scheduled again at 20:11:47 without opening the app, shown at 20:17:29 (inexact alarm window); tapping a reminder after a reboot opens FMC-SCR-01 | c12a – c12d |
| 13 | Sign out before the reminder, sign in again: it fires; another account: it does not | AC-23 | Passed: sign-out removed the alarm; the second account had none; signing in again restored it (20:35) and it was shown at 20:36:34 | c13a, c13b, c13c_17b |
| 14 | Airplane mode: saving keeps the note with a message; viewing shows "needs internet" with retry | AC-18, AC-29 | Passed, with observation 2 | c14a – c14k |
| 15 | Found, Parked somewhere new (confirm and cancel) | AC-19 – AC-21 | Passed. Found bug 2 (below), fixed and re-checked on the device: 2.4 km before replacing, 0 m after | c15a – c15f |
| 16 | Delete the account with a spot and a reminder: no reminder fires; the spot is gone in the emulator UI | AC-24 | Passed: the alarm was removed, the parking and user documents return 404, the account is gone from the auth emulator, the app returned to sign-in. The other signed-in device showed an empty Home, no alarm (see §8, account deletion) | c16a, c16b |
| 17 | Two emulators signed in to one account: the reminder only on the one where it was set | AC-27 | Passed with a second temporary AVD (same Android 17 image; the Nexus_6_API_26 image is not installed): same spot, end time and option shown on both, alarm and notification only on Pixel_8; "Found" on the second device cleared Pixel_8 | c17a, c17c, c17d, c13c_17b |
| 18 | TalkBack on Home and FMC-SCR-01; font size largest; Hebrew and English; light and dark | NFR-04, NFR-08, §8.4, §8.5 | Screen-reader items Failed (bug 3), fixed; TalkBack touch exploration, largest font (2.0), dark, Hebrew RTL Passed. TalkBack swipe navigation Not Tested (adb can't drive TalkBack gestures) | c18a – c18f |
| 19 | FMC-SCR-01 opens 20 times; 95% within 3 s | NFR-01 | Passed: 20/20 within 0.77 – 1.33 s (debug build), from the start of the tap until the Walking directions button is drawn, measured on the device | c19_load_times.txt |
| – | The bottom actions are reachable by scrolling | – | Passed, also with font 2.0 and dark | c15a, c18d |

**Bugs found on the device and fixed**

1. A reminder that was due was removed again: when the app returned from
   the background (or the alarm fired late) the spot was confirmed again
   and its re-sync cancelled the reminder ("Cannot find enqueued record").
   Now a due reminder for an unchanged spot stays
   (`parking_notifications.dart`); tests in "once due" group.
2. After "Parked somewhere new" FMC-SCR-01 kept the old distance ("4.4 km
   from you") instead of measuring from where the user is now
   (`parking_details_screen.dart`); test "replaced here: the distance is from
   where the user is now".
3. Screen readers read the note field together with the distance, the
   "Parking details" heading, "End time" and "Not set" (and as a heading);
   on Home the offline message was read with the next section. Each block is
   now its own item (`parking_details_screen.dart`,
   `parking_home_entry.dart`); tests "each block is read on its own" and
   "the message is read on its own".

**Observations (not changed)**

1. The first save or removal soon after a reconnect or app start sometimes
   fails within about 0.4 s with `cancelled` from the native Firestore SDK
   (seen with the local emulator). The app reports the failure and a retry
   works; a removal that was applied anyway is detected. A "Found" confirmed
   late leaves FMC-SCR-01 on "This parking is no longer saved" instead of
   returning to Home.
2. A note typed but not saved on FMC-SCR-01 is hidden while the screen shows
   the offline message (viewing needs the server, AC-29) and returns with
   the connection; FR-11 "text stays on screen" is met only in that sense.
   For the team to decide.
3. Declining Google Play's "Location Accuracy" prompt makes the reading fail
   at once, and the sheet shows the 15-second timeout text (shared location
   code).
4. On Google Maps' very first start its own sign-in and permission screens
   dropped the walking mode (Drive shown); once set up, Walk every time.
5. Not Find My Car: a cold start in airplane mode shows "No vehicles yet" on
   Home (vehicles feature), so the parking entry is hidden.

## 6. Setup and operations

No configuration: the packages come from `pubspec.yaml`, and the map uses
OpenStreetMap's public tiles without a key. The tile layer must identify the
app (`userAgentPackageName`) and show the credit, following the
[OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles/).

## 7. Decisions

| # | Decision | Why |
|---|---|---|
| D1 | A separate precise reading for FMC; Garage Finder keeps the approximate one (approved 29/12/2026) | The parking spot needs metres (FMC-FR-03); the town centre does not (GRF D1) |
| D2 | `flutter_map` with OpenStreetMap and `latlong2` (PRD §9.2; versions approved 29/12/2026) | No API key and no payment |
| D3 | Time rules (future end time, reminder still ahead) apply only to a newly selected end time or reminder | An ended spot must stay readable and editable until "Found" (FMC-FR-08, AC-14) |
| D4 | When 15 minutes is no longer ahead of the end time, no reminder is preselected | The PRD gives only 15 as the default; the user can still pick 5 or 10 |
| D5 | An accuracy the device does not report is not shown as approximate | FMC-FR-03 applies to the accuracy the device reports |
| D6 | One document `users/{uid}/parking/current`, written in a transaction after a server read | One spot per account, no duplicates on a double tap, nothing queued offline |
| D7 | The end time is stored as a timestamp | The rules compare it with the server's time |
| D8 | The reminder belongs to the device where its end time or reminder was last chosen, recorded in an account-scoped marker on that device | FMC-FR-07 (only on that device) and FR-14 (restored there after signing in again); the spot is shared by all devices |
| D9 | A change that failed without the server's answer counts as saved once the server's data shows it | A late commit must neither be reported as a failure forever nor be sent twice |
| D10 | No more than 100 units can be entered in a note, counted as the rules count (UTF-16); a character (emoji, flag, ZWJ sequence) that does not fit whole is not entered, never split (revised in step 8) | FMC-AC-08; the same count as the domain and the rules |
| D11 | When the location is read at once, "Parked here" saves without a sheet; the sheet opens only when the location can't be read | FMC §6.1: one tap, then FMC-SCR-01 |
| D12 | "Found" asks for confirmation, on the Home card and on FMC-SCR-01 (approved 30/12/2026; FMC-FR-12 and AC-19 updated in the PRD) | With "Found" on Home, one tap by mistake would remove the parking and its reminder |

## 8. Known limitations

- On Android 12 and later, the location question now offers "precise" or
  "approximate", also in Garage Finder, because the app declares both
  permissions. Garage Finder works with either answer.
- iOS: a user who allows only an approximate location is not asked for a
  precise one for this use; the parking is saved with the larger accuracy.
  iOS is configured but was not built.
- A write can't be cancelled once sent. If the server applies it just as
  the 15 s run out, the user was already told it failed and the change
  appears afterwards. It is only the change the user asked for, to the one
  document; the live view shows it, and an edit or removal never touches a
  newer spot. The screens (next steps) must take the spot from the live
  view, not from the save result.
- The rules check end times against the server's clock and the app against
  the device's. On a device whose clock is wrong, an end time a minute or
  two ahead may be rejected by the server and reported as failed.
- The reminder of a new spot is scheduled when the server's live data shows
  the spot (its time saved is the server's). If the connection drops right
  after saving, the reminder is scheduled once it returns, if still ahead.
- The parking reminder uses the existing "reminders" notification channel.
- The map uses OpenStreetMap's public tiles, which the tile policy allows
  only for light use (flutter_map prints this reminder in debug). Heavy use
  would need another tile provider. Tiles that fail to load leave the map
  blank; the markers, distance and directions still work.
- The date picker allows end times up to a year ahead; the PRD sets no
  limit.
- Checked on Android emulators only (Pixel_8 and a second Android 17 AVD),
  not on a physical phone or iOS. Not checked on a device: the approximate
  line (no approximate fix on the emulator) and TalkBack swipe navigation.
- Without the exact-alarm permission Android delivers the reminder inexactly:
  on the emulator up to about 2.5 minutes after its time (the window grows
  for reminders further ahead).
- The notification's texts were written for this step; the PRD gives none.
  The wording was approved on 29/12/2026.
- Sign-out cancels the reminder (existing `cancelAll`); the marker stays on
  the device for the same account. Account deletion clears it.
- Account deletion can't stop another signed-in device of the same
  account. That device keeps a valid sign-in token for up to an hour after
  the account is deleted, and the rules accept it, so a spot it saves after
  this device removed the spot would be left behind with no owner able to
  reach it. The same holds for every other kind of user data (vehicles,
  records). Closing it needs a server-side cleanup when an account is
  deleted (a Cloud Function), which would be a backend change to the shared
  project and needs approval.
- A save that timed out on this device (reported as failed) may still be
  committed by the server a moment later. If that happens while the account
  is being deleted, after the spot was removed, the spot would be left
  behind. The vehicles are deleted before the spot, so such a late commit
  has normally landed before the spot is removed; not reproduced.
- Account deletion clears the marker only on the device where it runs; a
  marker on another device stays (it holds times only, no location or
  note) and is never used again, because that account no longer exists.
  A reminder already scheduled on that device may still appear until it
  notices the account is gone and signs out (its sign-out cancels it);
  tapping it meanwhile shows that the spot is gone or cannot be loaded.
- `FirestoreParkingRepository` itself (the SDK calls) is not unit-tested
  (the project has no Firestore fake). Its logic is tested as pure
  functions, the rules on the emulator, and through the app in the Android
  flow test and the device checks (§5.1).

## 9. Requirement status

Reviewed against the FMC PRD v1.0 on 29/12/2026. ✅ = implemented and
covered by automated tests; device checks are listed in §5.1.

| Requirements | Status |
|---|---|
| FMC-FR-01 – FMC-FR-15 | ✅ Implemented. Device checks done on 29/12/2026 (§5.1); FR-11 see observation 2 |
| FMC-AC-01 – 08, 10, 13 – 16, 18 – 22, 24, 25, 29 | ✅ Automated (widget, app-level, rules; AC-03, 08, 13, 15 – 19, 21, 22, 24, 25 also in the Android flow test, passed on Pixel_8 on 29/12/2026) |
| FMC-AC-09, 11, 12, 17, 23, 27, 28 | ✅ Automated with fake notifications and links; passed on the device with real notifications, Google Maps / Chrome and two emulators (§5.1, #7 – #10, #13, #17) |
| FMC-AC-24 | ✅ Also passed on the device (§5.1, #16) |
| FMC-AC-05 | ✅ Automated; not tested on the device (§5.1, #5) |
| FMC-AC-26 | ✅ Passed on the device: shown in airplane mode (§5.1, #11) |
| FMC-NFR-02, 03, 05 – 08 | ✅ Automated (owner-only rules, nothing logged, server confirmation, errors at the field, 15 s limit, he/en and RTL/LTR) |
| FMC-NFR-04 | ✅ Labels, tap targets, contrast and text ×2 automated; on the device separate screen-reader items, TalkBack touch exploration, font 2.0, dark, Hebrew passed; TalkBack swipe navigation not tested (§5.1, #18) |
| FMC-NFR-01 | ✅ Passed on the device: 20/20 within 1.4 s (§5.1, #19) |

Open points from the review:

- The parking reminder's texts are not given by the PRD; the current
  wording was approved on 29/12/2026.
- FR-01 says the button is "next to" the refuel / charge button; it is
  placed directly below it (as in [navigation.md](../architecture/navigation.md));
  the placement was approved from the device screenshots on 29/12/2026.
- AC-10: a past end time shows its error next to the field when saving,
  not while the time is picked.

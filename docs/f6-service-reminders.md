# Service Reminders (REM)

| | |
|---|---|
| Status | ✅ Implemented |
| Source | `CarCare_PRD_ServiceReminders_v1.0` (13/12/2026); main PRD V1.2: FR-020 – 024, FR-035, FR-036, US-06, SCR-09, G5 |
| Responsible | Lana Safadi |
| Old number | F6; F3 in the Sprint 01 drafts |
| Last checked | 22/12/2026 (documentation and automated tests); notification delivery was measured on 14/12/2026 |

Sections 1 – 3 cover notification timing and the G5 test of 14/12/2026.
Sections 4 – 7 describe the feature and its requirement status. Decision
numbers such as D4 are those used in the code comments.

## 1. Scheduling strategy

Reminder notifications fire at **09:00 local time**, the day before and on
the due date. They are local notifications (`flutter_local_notifications`),
scheduled on the device. There is no server push.

| Exact alarms ("Alarms & reminders") | Mode | Delivery |
|---|---|---|
| Allowed | `exactAllowWhileIdle` | At 09:00, also in Doze |
| Not allowed, or revoked | `inexactAllowWhileIdle` (fallback) | Android may delay up to an hour (measured: §3.2) |

- **Permission.** `android.permission.SCHEDULE_EXACT_ALARM`. On Android 14
  and later, new installs do not get it by default; the user turns it on
  under *Alarms & reminders*.
- **Asking in context (D6).** The app never asks at start. When notifications
  become allowed after the user saves something that creates a reminder,
  a one-time explanation (Hebrew/English) is shown, then the system screen.
  If the user chooses "Not now", SCR-09 shows a banner, "Allow exact timing",
  which leads to the same explanation and screen.
- **Fallback.** Without the permission, reminders are scheduled
  approximately. If the permission is revoked between the check and the
  scheduling call (`exact_alarms_not_permitted`), that notification is
  rescheduled approximately.
- **Permission changes.** On every sync (app start, return to the
  foreground, any reminder change), the sync checks the permission. If it
  changed, every reminder notification is scheduled again in the new mode
  under the **same deterministic ids** (D8), which replaces them and leaves
  no duplicates. When the user revokes the permission, Android stops the app
  and cancels its exact alarms. The next start then reschedules everything
  approximately.

## 2. G5 testing interpretation (our decision)

The PRD (G5, REM-AC-12) requires notifications at the scheduled time, but
**does not specify a delivery tolerance**. For testing we use:

> **A notification is on time if it is delivered no more than 60 seconds
> after its scheduled time. G5 passes when at least 9 out of 10 test
> notifications are on time.**

How we test:

- We use the debug-only test menu on SCR-09 (D9). It schedules 10
  notifications with the same channel and scheduling mode as reminders.
- The app process is closed (killed, not force-stopped, because a force-stop
  cancels alarms).
- Delivery times are read from `dumpsys notification`.

## 3. Results (Pixel 8 emulator, Android API 37)

### 3.1 Exact alarms (`exactAllowWhileIdle`), app closed

The test scheduled 10 notifications one minute apart, from 21:15:16 to
21:24:16. The app process was killed before the first one.

| # | Scheduled | Delivered | Delay |
|---|---|---|---|
| 1 | 21:15:16 | 21:15:17 | ≤ 1 s |
| 2 | 21:16:16 | 21:16:16 | ≤ 1 s |
| 3 | 21:17:16 | 21:17:17 | ≤ 1 s |
| 4 | 21:18:16 | 21:18:16 | ≤ 1 s |
| 5 | 21:19:16 | 21:19:17 | ≤ 1 s |
| 6 | 21:20:16 | 21:20:16 | ≤ 1 s |
| 7 | 21:21:16 | 21:21:17 | ≤ 1 s |
| 8 | 21:22:16 | 21:22:16 | ≤ 1 s |
| 9 | 21:23:16 | 21:23:15 | ≤ 1 s |
| 10 | 21:24:16 | 21:24:16 | ≤ 1 s |

**10/10 within 60 s: G5 passes.** Delivery times were polled once a
second. A difference of ±1 s comes from that polling and from the small
offset between the host and device clocks.

`dumpsys alarm` shows the real 09:00 reminders with `window=0` (exact),
not the `window=+1h` of approximate alarms.

### 3.2 Approximate alarms (`inexactAllowWhileIdle`), before the change

| Test | Result |
|---|---|
| 10 notifications, one a minute, app closed | All 10 delivered, **30 s to 4 min 30 s late** |
| Real reminders at 09:00 | Delivered at 09:01:59 (+1 min 59 s) |
| 10 notifications at 09:00–09:09, scheduled the evening before | Five delivered, +53 s to +3 min 51 s (one within 60 s). The test was stopped at 09:07:52 with five still pending. Android had set a `window=+1h` |

With approximate alarms G5 **fails**. That is why we switched to exact
alarms when the user allows them.

### 3.3 Other checks

| Check | Result |
|---|---|
| SCR-09 banner when notifications are allowed but exact alarms are not | Shown; "Allow exact timing" shows the explanation, then the system *Alarms & reminders* screen |
| Allowed on that screen, then back to the app | Banner gone; all 7 reminder alarms rescheduled `window=0`; still 7, no duplicates |
| Not allowed (fresh install) | Reminders scheduled approximately (`window=+1h`), as the fallback |
| Tapping a notification while the app is closed (no activity, cold start) | Opens that reminder's details |
| Deleting a vehicle | Its scheduled notifications are cancelled |

Tapping Android's automatic group summary ("CarCare TEST · 11") opens the
app on the dashboard. That summary is created by Android, not by the app,
and carries no reminder.

Automated, on 14/12/2026: `flutter analyze` was clean and `flutter test`
passed (849 tests, including the exact-alarm sync and permission-flow tests).
Current results: [README.md](README.md#tests).

## 4. How the feature works

| Screen | File (`lib/features/reminders/presentation/`) |
|---|---|
| Reminders (SCR-09): Upcoming, Overdue, Completed | `reminders_screen.dart` |
| Reminder details: mark as done, turn off or on | `reminder_details_screen.dart` |
| Dashboard card | `dashboard_reminders_card.dart` |
| Completion and permission flows | `reminder_flows.dart` |

**Reminder types.** Reminders are based on **dates only**. There are no mileage
reminders, no repeating reminders, no snooze and no user-defined reminders.

| Type | Created | Document id |
|---|---|---|
| Insurance | Automatically from the vehicle's insurance expiry date | `insurance` |
| Vehicle licence | Automatically from the licence expiry date | `license` |
| Next service | When the user accepts the suggestion after a periodic service (6 months later by default) | `nextService_{recordId}` |

One document per source means that the same source never creates two reminders.
Insurance and licence reminders are written in the same transaction as the
vehicle. Vehicles saved before this feature are completed when the dashboard
opens.

**States.**

| State | Meaning |
|---|---|
| Upcoming | Active, due today or later |
| Overdue | Active and the date has passed. Calculated, not stored; no notification |
| Completed | Marked as done |
| Off | Turned off by the user; stays in the Upcoming tab and can be turned on again |

- When the vehicle's date changes, the reminder follows it. A completed one
  becomes active again; one that is off stays off (D4). When the date is
  removed, the reminder is deleted.
- Marking a next-service reminder as done asks for the service details and saves
  the reminder and a linked maintenance record in one write.
- The dashboard shows every overdue reminder and the nearest upcoming ones of
  the selected vehicle.
- An archived or deleted vehicle has no notifications. Signing out cancels all
  notifications of the account on the device.
- Tapping a notification opens that reminder's details.

## 5. Data and rules

`users/{uid}/vehicles/{vehicleId}/reminders/{reminderId}`: type, due date,
status (`active`, `completed` or `disabled`), source, the completed maintenance
record, owner, vehicle and server times. Notification ids are calculated from
the reminder and are not stored.

`firestore.rules` allows only the owner, only while the vehicle is active, only
the three ids above, and only the state changes described in §4. The due date
of an insurance or licence reminder must equal the vehicle's date.

## 6. Requirement status (PRD v1.0, 22/12/2026)

| Requirement | Status | Notes |
|---|---|---|
| REM-FR-01 Automatic insurance and licence reminders, turn off each one | ✅ | |
| REM-FR-02 Next-service suggestion | ✅ | |
| REM-FR-03 Notifications at 09:00, the day before and on the day | ✅ | Exact only when Android allows exact alarms (§1) |
| REM-FR-04 Date change replaces notifications | ✅ | |
| REM-FR-05 Open from a notification, mark as done, linked record | ✅ | |
| REM-FR-06 Explanation without permission | ✅ | |
| REM-FR-07 Overdue | ✅ | |
| REM-FR-08 Three tabs, "Mark as done", permission banner | ✅ | |
| REM-FR-09 Dashboard | ✅ | |
| REM-FR-10 No notifications for an archived vehicle | ✅ | |
| REM-FR-11 Owner only, network failure | ✅ | |

Acceptance criteria REM-AC-01 – 11 are covered by automated tests. REM-AC-12
(G5) passed on an Android emulator with exact alarms (10 of 10) and failed with
approximate alarms (§3). It was not repeated on a physical device or after
14/12/2026.

## 7. Tests and limitations

| File | Covers |
|---|---|
| `test/features/reminders/reminder_domain_test.dart` | States, tabs, following the vehicle's date |
| `test/features/reminders/reminder_schedule_test.dart` | Notification times |
| `test/features/reminders/reminder_notification_sync_test.dart` | Scheduling, replacing and cancelling |
| `test/features/reminders/vehicle_reminder_backfill_test.dart` | Vehicles saved before this feature |
| `test/features/reminders/reminders_flows_test.dart` | Screens, completion, permission, dashboard |
| `test/features/reminders/reminders_responsive_test.dart` | Phone sizes, languages, accessibility |
| `test_emulator/firestore_rules_test.dart` | Security rules |

- Without the exact-alarm permission, notifications can be late (§3.2).
- Notifications are scheduled per device. A second device schedules them after
  the user signs in there and opens the app.
- iOS notifications have not been tested.
- The test menu on SCR-09 exists in debug builds only.

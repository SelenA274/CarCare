# Service Reminders (REM)

| | |
|---|---|
| Feature ID | `REM` |
| Status | ✅ Implemented |
| Feature PRD | `CarCare_PRD_ServiceReminders_v1.0.docx` (13/12/2026), based on main PRD V1.1 |
| Main PRD V1.2 | FR-020 – FR-024, FR-035, FR-036, US-06, SC-04, SCR-09, SCR-02, NFR-14, G5 |
| Responsible | Lana Safadi |
| Code | `lib/features/reminders/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)); notification delivery measured on 14/12/2026 (§5.2) |

Status legend: [README.md](../README.md#status-legend). Decision numbers such as
D4 are those used in the code comments.

## 1. Scope

**Included:** automatic insurance and licence reminders from the vehicle's
dates, each of which can be turned off; the next-service suggestion after a
periodic service; notifications at 09:00 the day before and on the due date;
rescheduling when a date changes; opening a reminder from a notification and
marking it as done (with a linked maintenance record for a service); an
explanation when notifications are not allowed; overdue reminders; SCR-09 and
the dashboard card; no notifications for archived vehicles.

**Not included:** reminders are based on **dates only**. There are no mileage
reminders, no repeating reminders and no snooze (future items, "Could", in main
PRD §7), and no user-defined reminders.

**Depends on:** [GAR](GAR-my-garage.md) (insurance and licence dates, vehicle
status) and [MNT](MNT-maintenance-log.md) (periodic service, completion record).

## 2. Screens

| Screen | File (`lib/features/reminders/presentation/`) |
|---|---|
| Reminders (SCR-09): Upcoming, Overdue, Completed | `reminders_screen.dart` |
| Reminder details: mark as done, turn off or on | `reminder_details_screen.dart` |
| Dashboard card | `dashboard_reminders_card.dart` |
| Completion and permission flows | `reminder_flows.dart` |

## 3. Implementation

### 3.1 Reminders

| Type | Created | Document id |
|---|---|---|
| Insurance | Automatically from the vehicle's insurance expiry date | `insurance` |
| Vehicle licence | Automatically from the licence expiry date | `license` |
| Next service | When the user accepts the suggestion after a periodic service (6 months later by default) | `nextService_{recordId}` |

One document per source means that the same source never creates two reminders.
Insurance and licence reminders are written in the same transaction as the
vehicle. Vehicles saved before this feature are completed when the dashboard
opens.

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
- The dashboard shows every overdue reminder of the selected vehicle, marked
  "Overdue", then the nearest upcoming one. SCR-09 opens from My car.
- An archived or deleted vehicle has no notifications. Signing out cancels all
  notifications of the account on the device.
- Tapping a notification opens that reminder's details.

### 3.2 Scheduling

Reminder notifications fire at **09:00 local time**, the day before and on
the due date. They are local notifications (`flutter_local_notifications`),
scheduled on the device. There is no server push.

| Exact alarms ("Alarms & reminders") | Mode | Delivery |
|---|---|---|
| Allowed | `exactAllowWhileIdle` | At 09:00, also in Doze |
| Not allowed, or revoked | `inexactAllowWhileIdle` (fallback) | Android may delay up to an hour (measured: §5.2.2) |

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

## 4. Data and security rules

`users/{uid}/vehicles/{vehicleId}/reminders/{reminderId}`: type, due date,
status (`active`, `completed` or `cancelled`; `cancelled` is the "Off" state of
§3.1, turned off by the user and reversible), source, the completed maintenance
record, owner, vehicle and server times. Notification ids are calculated from
the reminder and are not stored (D-08 in [prd-status.md](../prd-status.md#3-requirements-implemented-differently)).

`firestore.rules` allows only the owner, only while the vehicle is active, only
the three ids above, and only the state changes described in §3.1. The due date
of an insurance or licence reminder must equal the vehicle's date.

## 5. Tests

### 5.1 Automated tests

| File | Covers |
|---|---|
| `test/features/reminders/reminder_domain_test.dart` | States, tabs, following the vehicle's date |
| `test/features/reminders/reminder_schedule_test.dart` | Notification times |
| `test/features/reminders/reminder_notification_sync_test.dart` | Scheduling, replacing and cancelling |
| `test/features/reminders/vehicle_reminder_backfill_test.dart` | Vehicles saved before this feature |
| `test/features/reminders/reminders_flows_test.dart` | Screens, completion, permission, dashboard |
| `test/features/reminders/reminders_responsive_test.dart` | Phone sizes, languages, accessibility |
| `test_emulator/firestore_rules_test.dart` | Security rules |

Automated, on 14/12/2026: `flutter analyze` was clean and `flutter test`
passed (849 tests, including the exact-alarm sync and permission-flow tests).
Current results: [README.md](../README.md#tests).

### 5.2 G5 notification test (14/12/2026)

**Interpretation (our decision).** The PRD (G5, REM-AC-12) requires
notifications at the scheduled time, but **does not specify a delivery
tolerance**. For testing we use:

> **A notification is on time if it is delivered no more than 60 seconds
> after its scheduled time. G5 passes when at least 9 out of 10 test
> notifications are on time.**

How we test:

- We use the debug-only test menu on SCR-09 (D9). It schedules 10
  notifications with the same channel and scheduling mode as reminders.
- The app process is closed (killed, not force-stopped, because a force-stop
  cancels alarms).
- Delivery times are read from `dumpsys notification`.

Results on a Pixel 8 emulator, Android API 37:

#### 5.2.1 Exact alarms (`exactAllowWhileIdle`), app closed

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

#### 5.2.2 Approximate alarms (`inexactAllowWhileIdle`), before the change

| Test | Result |
|---|---|
| 10 notifications, one a minute, app closed | All 10 delivered, **30 s to 4 min 30 s late** |
| Real reminders at 09:00 | Delivered at 09:01:59 (+1 min 59 s) |
| 10 notifications at 09:00–09:09, scheduled the evening before | Five delivered, +53 s to +3 min 51 s (one within 60 s). The test was stopped at 09:07:52 with five still pending. Android had set a `window=+1h` |

With approximate alarms G5 **fails**. That is why we switched to exact
alarms when the user allows them.

#### 5.2.3 Other checks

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

## 6. Setup and operations

- Exact timing needs the user to allow *Alarms & reminders* (§3.2); the app
  works without it, with approximate timing.
- The test menu on SCR-09 exists in debug builds only (D9).

## 7. Decisions

| # | Decision |
|---|---|
| D4 | When the vehicle's date changes, a completed reminder becomes active again; one that is off stays off |
| D6 | Exact-alarm permission is asked in context, never at start; a banner on SCR-09 offers it again |
| D8 | Notification ids are deterministic and calculated from the reminder, so rescheduling replaces and never duplicates |
| D9 | A debug-only test menu on SCR-09 schedules test notifications for G5 |
| – | G5 tolerance: 60 s, at least 9 of 10 on time (§5.2) |

## 8. Known limitations

- Without the exact-alarm permission, notifications can be late (§5.2.2).
- Notifications are scheduled per device. A second device schedules them after
  the user signs in there and opens the app.
- iOS notifications have not been tested.
- G5 was not repeated on a physical device or after 14/12/2026.
- The load-time target (REM-NFR-02) has not been measured.

## 9. Requirement status (PRD v1.0)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| REM-FR-01 Automatic insurance and licence reminders, turn off each one | ✅ | |
| REM-FR-02 Next-service suggestion | ✅ | |
| REM-FR-03 Notifications at 09:00, the day before and on the day | ✅ | Exact only when Android allows exact alarms (§3.2) |
| REM-FR-04 Date change replaces notifications | ✅ | |
| REM-FR-05 Open from a notification, mark as done, linked record | ✅ | |
| REM-FR-06 Explanation without permission | ✅ | |
| REM-FR-07 Overdue | ✅ | |
| REM-FR-08 Three tabs, "Mark as done", permission banner | ✅ | |
| REM-FR-09 Dashboard | ✅ | One upcoming reminder instead of three since 23/12/2026 (D-14) |
| REM-FR-10 No notifications for an archived vehicle | ✅ | |
| REM-FR-11 Owner only, network failure | ✅ | |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| REM-AC-01 – REM-AC-11 | ✅ | Automated tests |
| REM-AC-12 (G5) | ✅ | Passed on an Android emulator with exact alarms (10 of 10, 14/12/2026); fails with approximate alarms (§5.2) |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| REM-NFR-01 Notifications (NFR-14, G5) | ✅ | §5.2; Android emulator only |
| REM-NFR-02 Performance, SCR-09 in 3 s | Not measured | |
| REM-NFR-03 Owner-only rules | ✅ | Rules tests |
| REM-NFR-04 Accessibility | 🟡 | Automated accessibility checks pass; no TalkBack walkthrough recorded |
| REM-NFR-05 Server confirmation, no duplicates | ✅ | |
| REM-NFR-06 Error handling | ✅ | |
| REM-NFR-07 Localization | ✅ | Hebrew and English widget tests |

PRD ↔ code differences: [prd-status.md](../prd-status.md).

# F6 – Service Reminders (REM): notification timing and G5 testing

Status: **implemented, tested on the QA emulator**, 14/12/2026.
Source: `docs/CarCare_PRD_ServiceReminders_v1.0.docx` (REM), master PRD
v1.1 (G5, REM-AC-12).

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

Automated: `flutter analyze` is clean, and `flutter test` passes (849
tests, including the exact-alarm sync and permission-flow tests).

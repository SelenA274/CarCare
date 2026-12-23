# PRD – F3: Service Reminders

> **Historical planning draft (13/12/2026), superseded.** Kept unchanged below.
> The official requirements are in `CarCare_PRD_ServiceReminders_v1.0`; this draft
> uses the same ID prefix with **different meanings**. It differs from the
> official PRD, for example: mileage-based and repeating reminders, a "due soon" state, and no notifications.
> What was built: [features/REM-service-reminders.md](../../features/REM-service-reminders.md).

| | |
|---|---|
| Product | CarCare – Smart Vehicle Management |
| Feature ID | F3 (requirement prefix `REM-`) |
| Responsible student | **Selen Amasha** |
| Version / date | 1.0 · 13/12/2026 |
| Status | **Planned – not implemented** |
| PRD v1.1 mapping | Maintenance reminders (README goal "Receive maintenance reminders"); IDs to confirm (OQ-S3) |
| Depends on | F1 My Garage (vehicle + odometer). F2 optional (Could: "mark done" creates a record; shares `ServiceType`) |

## 1. Feature overview

Service Reminders let the owner set reminders for upcoming car tasks: oil change, annual test (טסט), insurance renewal, tyre rotation and so on. Each reminder can be due by **date**, by **mileage**, or by both, whichever comes first. CarCare compares reminders with today's date and the vehicle's odometer and shows each one as *Overdue*, *Due soon* or *Upcoming*. The dashboard highlights what needs attention, and the user marks a reminder done, optionally repeating it.

This sprint covers **in-app** reminders only. Push or system notifications are a later extension; they need a new package, permissions and background scheduling.

## 2. Problem statement

Most car tasks are due either on a date (annual test, insurance, licence renewal) or after a number of kilometres (oil every 10,000–15,000 km). Owners rely on a garage sticker on the windscreen or on memory. Both fail: stickers fade, and mileage-based deadlines are hard to track mentally. A missed annual test or insurance renewal is illegal to drive with, and overdue servicing causes expensive damage. Generic calendar apps can't handle mileage-based deadlines.

## 3. Goals and non-goals

### Goals
- G1: Create a reminder in under 30 seconds.
- G2: Within one screen (dashboard), the user sees every overdue or due-soon task across all vehicles.
- G3: Status is always correct for the current date and the vehicle's latest odometer.
- G4: Recurring tasks continue automatically after being marked done.

### Non-goals
- Push / local notifications, e-mail or SMS (future; noted in §12 as an extension).
- Automatic mileage estimation from driving habits.
- Calendar sync.
- Manufacturer service schedules.

## 4. User type

Signed-in vehicle owner, for their own vehicles only.

## 5. User stories

| ID | Story | Implements |
|---|---|---|
| REM-US-01 | As a vehicle owner, I want to create a reminder due on a date, at a mileage, or both, so that I don't miss a service or renewal. | REM-FR-01, 02 |
| REM-US-02 | As a vehicle owner, I want to see each reminder's status (overdue / due soon / upcoming) with how much time or distance is left, so that I know what to do first. | REM-FR-03, 04 |
| REM-US-03 | As a vehicle owner, I want the dashboard to show what needs attention across all my cars, so that I see it as soon as I open the app. | REM-FR-05 |
| REM-US-04 | As a vehicle owner, I want to mark a reminder done and have a repeating one rescheduled, so that I don't re-enter it every time. | REM-FR-06, 07 |
| REM-US-05 | As a vehicle owner, I want to edit or delete a reminder, so that it matches my real plans. | REM-FR-08 |

## 6. Functional requirements

| ID | Requirement | Priority |
|---|---|---|
| REM-FR-01 | The system allows creating a reminder for a vehicle with a type (shared service types + `insurance`, `licenceRenewal`, `other` with custom title) and at least one of: due date, due odometer (km). | Must |
| REM-FR-02 | The system allows an optional repeat interval: every N months (1–60) and/or every N km (500–100,000). | Should |
| REM-FR-03 | The system computes status: **Overdue** if the due date is before today or the vehicle odometer ≥ due km; **Due soon** if the due date is within 14 days or the remaining distance ≤ 1,000 km; otherwise **Upcoming**. With both conditions, the more urgent one wins. | Must |
| REM-FR-04 | The reminders section on vehicle details lists active reminders sorted by urgency (overdue → due soon → upcoming, then nearest due), each showing status, "in 12 days" / "3 days overdue" and/or "in 800 km" / "1,200 km overdue". | Must |
| REM-FR-05 | The dashboard shows a "Needs attention" card listing overdue and due-soon reminders of all vehicles (vehicle name + task). Tapping an item opens that vehicle. Hidden when nothing needs attention. | Must |
| REM-FR-06 | The system allows marking a reminder done. A non-repeating reminder moves to "Completed"; a repeating one is rescheduled from the completion date and/or the current odometer. | Must |
| REM-FR-07 | When marking done, the user may also add a maintenance record prefilled with type, date and odometer (if F2 exists). | Could |
| REM-FR-08 | The system allows editing and deleting reminders (deletion confirmed). | Must |
| REM-FR-09 | Completed reminders can be viewed in a collapsed "Completed" list (latest 20). | Should |
| REM-FR-10 | Reminder data is readable/writable only by the owner (rules). | Must |

## 7. Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| REM-NFR-01 | Correctness | Status calculation is a pure function `ReminderStatus statusOf(reminder, odometerKm, today)` with full unit-test coverage of all boundaries; the clock is injected (no `DateTime.now()` inside logic). |
| REM-NFR-02 | Security | Owner-only rule; validation: at least one of `dueDate`/`dueOdometerKm`. |
| REM-NFR-03 | Performance | The dashboard attention card loads within 2 s for ≤ 10 vehicles × 20 reminders (one listener per vehicle, or a collection-group query only if approved with its index). |
| REM-NFR-04 | Offline | Cached reminders shown offline; status computed locally from cached data; writes queued; friendly network messages; no crash. |
| REM-NFR-05 | Accessibility | Status is conveyed by **text + icon**, never colour alone; contrast ≥ 4.5:1 in both themes; screen reader reads "Oil change, overdue by 3 days". |
| REM-NFR-06 | Localization | HE/EN, plural forms via ICU (`{count, plural, …}`) for days and km; RTL/LTR; numbers LTR. |
| REM-NFR-07 | Reliability | "Mark done" for repeating reminders updates the reminder (and the optional record) in one batch. No double submit. |

## 8. User flow

```mermaid
flowchart TD
  A[Dashboard] -->|Needs attention item| B[Vehicle details]
  A -->|Open vehicle| B
  B --> C[Reminders section]
  C -- Add reminder --> D[Reminder form]
  D -- Save: no date and no km --> D
  D -- Save valid --> C
  C -- Mark done --> E{Repeating?}
  E -- Yes --> F[Rescheduled, stays active] --> C
  E -- No --> G[Moved to Completed] --> C
  C -- Tap reminder --> H[Reminder form - edit / delete]
  H --> C
```

## 9. UI requirements

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| SCR-02 Dashboard (card) | Cross-vehicle attention list | Open vehicle | Vehicle details |
| SCR-05 Vehicle details (section) | Active reminders with status | Add, mark done, open, show completed | Reminder form |
| SCR-08 Reminder form | Create / edit | Save, Delete (edit), back | Vehicle details |

```
SCR-02 Dashboard (card)               SCR-05 Reminders section          SCR-08 Reminder form
┌───────────────────────────┐        ┌───────────────────────────┐    ┌───────────────────────────┐
│ ⚠ Needs attention (2)     │        │ Reminders          [+ Add]│    │ ←  New reminder           │
│ • Mazda 3 – Annual test   │        │ ⛔ Annual test            │    │ Type *      [Annual test▾]│
│   Overdue by 3 days       │        │   Overdue by 3 days  [✓]  │    │ Due date    [01/01/2027 ] │
│ • Yaris – Oil change      │        │ ⏰ Oil change             │    │ Due at (km) [95,000     ] │
│   Due in 600 km           │        │   in 600 km          [✓]  │    │ (at least one is required)│
└───────────────────────────┘        │ 🗓 Insurance              │    │ Repeat every              │
┌───────────────────────────┐        │   in 2 months        [✓]  │    │ [12] months  [15,000] km  │
│ (vehicle list – F1)       │        │ ▸ Completed (4)           │    │ Notes [________________]  │
└───────────────────────────┘        └───────────────────────────┘    │ [         Save        ]   │
                                                                      └───────────────────────────┘
```

Status visuals use existing Design System tokens (error, warning-equivalent, neutral) plus icons and text labels.

## 10. Data requirements

Path: `users/{uid}/vehicles/{vehicleId}/reminders/{reminderId}`.

| Field | Type | Required | Validation |
|---|---|---|---|
| `type` | string enum | yes | `ServiceType` values + `insurance`, `licenceRenewal`, `other` |
| `customTitle` | string | if `other` | 1–40 chars |
| `dueDate` | timestamp (date only) | one of the two | any date (past allowed: immediately overdue, after confirmation) |
| `dueOdometerKm` | int | one of the two | 1 … 2,000,000 |
| `repeatMonths` | int | no | 1–60 |
| `repeatKm` | int | no | 500–100,000 |
| `notes` | string | no | ≤ 200 chars |
| `isCompleted` | bool | yes | default false |
| `completedAt` | timestamp | if completed | — |
| `createdAt` / `updatedAt` | timestamp | yes | server timestamps |

Status is **derived, never stored** (it depends on today and on the vehicle odometer).
Relationship: `Vehicle 1 ─ * Reminder`. Query: `where('isCompleted', isEqualTo: false)`.

Rescheduling: `newDueDate = completionDate + repeatMonths` (clamped to month end); `newDueKm = currentOdometer + repeatKm`.

## 11. Acceptance criteria

| ID | Given | When | Then |
|---|---|---|---|
| REM-AC-01 | the reminder form | the user saves with neither date nor km | an error explains at least one is required; nothing saved |
| REM-AC-02 | today 13/12/2026 | a reminder due 20/12/2026 is shown | status Due soon, "in 7 days" |
| REM-AC-03 | today 13/12/2026 | due 10/12/2026 | status Overdue, "3 days overdue" |
| REM-AC-04 | odometer 94,400 | due at 95,000 km | Due soon, "in 600 km"; after the odometer is updated to 95,100 → Overdue, "100 km overdue" |
| REM-AC-05 | due date in 2 months and due km already passed | shown | Overdue (most urgent wins) |
| REM-AC-06 | an overdue reminder on any vehicle | the dashboard opens | the Needs attention card lists it with vehicle name; tapping opens that vehicle |
| REM-AC-07 | no overdue or due-soon reminders | the dashboard opens | no attention card |
| REM-AC-08 | a repeating reminder (12 months / 15,000 km), odometer 95,100 | marked done on 13/12/2026 | it stays active, due 13/12/2027 or 110,100 km |
| REM-AC-09 | a non-repeating reminder | marked done | it moves to Completed |
| REM-AC-10 | no network | opening / saving | cached data shown, status computed, failures show network message, no crash |
| REM-AC-11 | HE/EN, Light/Dark, small phone, 2× text | each F3 surface is shown | no overflow; status readable without colour; correct plurals |

## 12. Edge cases

- Due today → Due soon (not overdue). Boundaries at exactly 14 days and exactly 1,000 km are Due soon.
- Vehicle has no odometer value → km-based status shows "Add the odometer to track this reminder" (Upcoming), not an error.
- Odometer decreased (F1 confirmation) → status recomputed; reminder may leave Overdue.
- Month-end rescheduling (31/01 + 1 month → 28/02 or 29/02).
- Time zone / midnight: dates compared as local calendar dates.
- Vehicle deleted → its reminders are deleted with it (F1 batch) and disappear from the dashboard card.
- Many reminders → card shows the 5 most urgent + "and N more".
- **Extension (not this sprint):** local notifications via `flutter_local_notifications` for date-based reminders; needs Android 13+ notification permission, exact-alarm policy and team approval for the new dependency.

## 13. Implementation plan (F3)

```
lib/features/reminders/
  domain/reminder.dart                  entity + ReminderType
  domain/reminder_status.dart           enum + pure statusOf(...) + remaining time/km
  domain/reminder_schedule.dart         pure rescheduling (month clamping)
  domain/reminder_repository.dart       watchActive(uid, vehicleId), watchCompleted, add, update, delete, markDone
  domain/reminder_validators.dart
  data/firestore_reminder_repository.dart
  application/reminder_list_controller.dart     (injected clock)
  application/attention_controller.dart         combines vehicles (F1) + reminders
  application/reminder_form_controller.dart
  presentation/reminders_section.dart
  presentation/reminder_form_screen.dart
  presentation/attention_card.dart              on the dashboard
lib/shared/clock.dart                   tiny Clock abstraction for testability
test/helpers/fake_reminder_repository.dart
test/features/reminders/*_test.dart
integration_test/reminders_flow_test.dart
```

Order: status + schedule pure logic with exhaustive unit tests (first, because everything depends on it) → entity/validators → fake repo + controllers → form → section → attention card → Firestore implementation → integration test → l10n plurals/a11y/responsive → screenshots.

## 14. Testing requirements

| Type | Cases |
|---|---|
| Unit | status table: date only / km only / both; boundaries (today, +14, +15 days; 1,000/1,001 km remaining; exactly due); no odometer; rescheduling (month-end, leap year, km); validators |
| Controller | sorting by urgency; attention aggregation across vehicles; mark done repeating vs single; double submit; error states |
| Widget | form "at least one" rule + live re-validation; section rendering for each status; attention card shown/hidden; navigation to vehicle; plurals EN/HE; Light/Dark; sizes; 2× text; a11y (status not colour-only) |
| Integration (emulators) | add vehicle → reminder due by km → update odometer → becomes overdue → appears on dashboard → mark done (repeating) → rescheduled |
| Manual | airplane mode; TalkBack reads status; change device date (emulator) to confirm date-based status |

## 15. Definition of Done

Sprint DoD ([README §5](README.md#definition-of-done-applies-to-every-feature)) plus: 100 % branch coverage of `statusOf` and the rescheduling logic; the dashboard attention card verified with at least two vehicles.

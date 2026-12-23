# Architecture

Current structure of the app and its backend. Details of one feature are in
its own document ([README.md](README.md)).

## 1. Overview

```
Flutter app (Android; iOS configured, not built)
  ├─ Firebase Authentication     email and password
  ├─ Cloud Firestore             all structured data, owner-only rules
  ├─ Firebase AI Logic           Gemini, protected by App Check
  ├─ Supabase Edge Function      carcare-files → private bucket + quota (Postgres)
  └─ Local notifications         reminders, scheduled on the device
```

There is one environment, `carcare-f449a` ([environments.md](environments.md)).

## 2. Code layout

```
lib/
  main.dart            connects the services and starts the app
  app/                 app widget, AuthGate, environment, theme, language
  features/<feature>/
    domain/            entities, validation, repository interfaces (pure Dart)
    data/              Firestore, AI and device implementations
    application/       controllers (ChangeNotifier)
    presentation/      screens and widgets
  shared/              AI layer, files, errors, formatting, common widgets
  l10n/                app_he.arb (template), app_en.arb, generated code
```

| Folder | Feature |
|---|---|
| `lib/features/vehicles` | GAR |
| `lib/features/maintenance` | MNT |
| `lib/features/fuel` | FUEL |
| `lib/features/expenses` | EXP; also the dashboard record section and the shared record links |
| `lib/features/reminders` | REM |
| `lib/features/invoices` | INV |
| `lib/features/assistant` | AI |
| `lib/features/auth`, `lib/features/account` | Sign-in, settings, account deletion |
| `lib/features/dashboard` | SCR-02 |

Not every feature has every layer (for example, `dashboard` has only
`presentation/`). There is no state-management or router package: controllers
are `ChangeNotifier`s, services are passed through constructors
(`GarageServices`), and tests replace them with fakes from `test/helpers/`.

## 3. Screens and navigation

`AuthGate` shows SCR-01 when signed out and SCR-02 when signed in. All other
screens are pushed with `Navigator`.

| Screen | Name | Opened from |
|---|---|---|
| SCR-01 | Sign in / register / reset password | Start, signed out |
| SCR-02 | Dashboard | Start, signed in |
| SCR-03 | Vehicle list (Active / Archive) | SCR-02 |
| SCR-04 | Vehicle form | SCR-02, SCR-03, SCR-05 |
| SCR-05 | Vehicle details | SCR-02, SCR-03 |
| SCR-06 | Maintenance history, form, details | SCR-02, SCR-05 |
| SCR-07 | Expenses | SCR-02, SCR-05 |
| SCR-08 | Fuel and charging log, refuel form, charging form | SCR-02, SCR-05, SCR-07 |
| SCR-09 | Reminders | SCR-02, SCR-05, a notification |
| SCR-10 | AI assistant | SCR-02 |
| SCR-12 | Invoice scanning | SCR-02 |
| SCR-13 | Account settings | Account menu on SCR-02 |

SCR-11 (comparison of models) was cancelled in main PRD V1.1.

## 4. Data model (Firestore)

```
users/{uid}                                    AI consent, home tariff
users/{uid}/vehicles/{vehicleId}               vehicle
  …/maintenance/{recordId}                     maintenance records
  …/fuel/{recordId}                            refuels
  …/charging/{recordId}                        charges
  …/expenses/{expenseId}                       expenses
  …/reminders/{insurance | license | nextService_{recordId}}
  …/invoices/{invoiceId}                       scanned invoices
```

Conventions:

- Dates are calendar dates, `YYYY-MM-DD`, without a time. A charge also has a
  local time, `HH:MM`, to order charges on one day.
- Money is a whole number of agorot (₪1 = 100). The home tariff is a whole
  number of 1/10,000 ₪ per kWh.
- Times of creation and update come from the server.
- Consumption, energy cost, totals and "overdue" are calculated when read, never stored.
- The vehicle type (`fuelType`) decides whether refuelling and charging are
  offered and which figure is shown ([f1-my-garage.md §3](f1-my-garage.md)).

Field lists: vehicle in [f1-my-garage.md §3](f1-my-garage.md), records in
[records-maintenance-fuel-expenses.md](records-maintenance-fuel-expenses.md),
reminders in [f6-service-reminders.md](f6-service-reminders.md), invoices in
[f7-invoice-scanning.md §3](f7-invoice-scanning.md).

## 5. Security rules

`firestore.rules` allows a signed-in user to reach only `users/{uid}/…` of
their own account. It validates every field, allows new records only under an
active vehicle, keeps archived vehicles read-only, and denies every path that
is not listed. The rules are tested in
`test_emulator/firestore_rules_test.dart`.

Deploying the rules needs the team's approval:

```
firebase deploy --only firestore:rules --project carcare-f449a
```

## 6. Saving data

- Firestore's local cache is off; there is no offline mode.
- A save succeeds only after the server confirms it, within 15 s. Otherwise the
  form keeps its values and offers a retry.
- The document id is created once per form, so a retry or a double tap never
  creates a second document.

The reasoning and the measured emulator behaviour are in
[f1-my-garage.md §2](f1-my-garage.md).

## 7. Files

Vehicle photos, maintenance attachments and invoices are stored in the private
Supabase bucket `carcare-files`, below `users/{uid}/vehicles/{vehicleId}/`. The
app reaches it only through the `carcare-files` Edge Function, which checks the
Firebase ID token, the path, the size (10 MB), the type (JPG, PNG, PDF) and the
quota (100 MB per user). See [f1-my-garage.md §4](f1-my-garage.md).

## 8. AI

`lib/shared/ai/` is shared by INV and AI: Gemini through Firebase AI Logic, a
30 s limit, at most 10 requests per minute, JSON answers with a fixed schema,
and logs without content. What each feature sends is described in
[f7-invoice-scanning.md](f7-invoice-scanning.md) and
[f8-ai-assistant.md](f8-ai-assistant.md).

## 9. Language and appearance

Hebrew (right to left, default) and English. All texts come from
`lib/l10n/app_he.arb` and `app_en.arb`. The language and the theme (light, dark
or system) are stored on the device.

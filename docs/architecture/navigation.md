# Main navigation

Approved by the team on 23/12/2026. Code: `lib/app/shell/`,
`lib/features/dashboard/` and
`lib/features/vehicles/presentation/my_car_screen.dart`. Differences from the
PRDs are listed in [prd-status.md §3](../prd-status.md#3-requirements-implemented-differently)
(D-13 – D-15).

## 1. Bottom bar

Icons only; every icon has a name for screen readers and a tooltip. The order
follows the reading direction and **Add** is always in the centre.

| Place | Name | Content |
|---|---|---|
| 1 | Home | Refuel and/or charge button (by vehicle type), Find My Car ("Parked here" button, or the "Car parked" card that opens the parking screen), overdue reminders and the nearest upcoming one, this month's expenses, latest consumption |
| 2 | My car | Vehicle photo (optional) and one card each: vehicle details, maintenance, reminders, fuel and charging, expenses |
| 3 | Add | A list, not a page: maintenance, expense, scan an invoice. It names the vehicle that gets the record |
| 4 | Services | AI assistant, Garage Finder |
| 5 | My account | Account, language, appearance, home tariff, notifications, sign-out, account deletion |

The vehicle's name at the top of Home and My car opens the vehicle list:
choose a vehicle, add one, or open My Garage (active and archived vehicles).

## 2. States

| State | Behaviour |
|---|---|
| No vehicle | Home and My car show one "Add vehicle" button. Add explains that a vehicle is needed first. Services and My account work as usual |
| Only archived vehicles | The same, with a link to My Garage |
| Loading fails | Message and retry |
| No AI service | The assistant and invoice scanning stay visible; opening one explains that it is not available |

## 3. Rules for new features

1. A feature has **one** entry. Information about the vehicle goes to My car;
   something that finds a place or helps on the road goes to Services.
2. Add holds only records that are entered often, at most six.
3. Services gets category headings only when it has more than six tiles.
4. An entry is added together with its feature, never before it.

Find My Car has its entry on Home only, below the refuel or charge button,
because it is used right after parking
([FMC](../features/FMC-find-my-car.md)). Its parking reminder notification
also opens the parking screen, from any page.

Planned, without an entry today: Fuel Station Finder (Services) and
reminders created by the user (Add).

## 4. Acceptance criteria

Tested in `test/app/navigation_test.dart` unless another file is named.

| ID | Criterion |
|---|---|
| NAV-AC-01 | The bar shows five icons without text, each with an accessible name, in reading order, with Add in the centre (Hebrew and English) |
| NAV-AC-02 | The current page is announced as selected |
| NAV-AC-03 | Back on another page returns to Home |
| NAV-AC-04 | Without a vehicle, Home and My car offer to add one, Add explains why, and Services and My account work |
| NAV-AC-05 | Archived vehicles can be opened when there is no active vehicle |
| NAV-AC-06 | Changing the vehicle applies to Home, My car and Add |
| NAV-AC-07 | Refuel and charge are on Home only, the logs in My car only, and details opened from My car do not repeat the links |
| NAV-AC-08 | Without an AI service, the assistant and invoice scanning explain that they are not available (`assistant_flow_test.dart`, `invoice_scan_flow_test.dart`) |
| NAV-AC-09 | No overflow on a small phone at 2× text, in both languages and themes; tap targets, labels and contrast meet the guidelines |

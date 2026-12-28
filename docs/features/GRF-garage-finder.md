# Garage Finder (GRF)

| | |
|---|---|
| Feature ID | `GRF` |
| Status | 🟡 Implemented; device checks are open (§8) |
| Feature PRD | `CarCare_PRD_GarageFinder_v1.0.docx`, based on main PRD V1.3 |
| Main PRD V1.3 | §7, §12 (location), FR-032, NFR-01, NFR-05, NFR-07, NFR-10 – NFR-12, NFR-17 |
| Responsible | Selen Amasha |
| Code | `lib/features/garage_finder/`, `lib/shared/location/`, `lib/shared/links/`, `tool/build_garages.dart` |
| Last checked | 28/12/2026, branch `feature/garage-finder` |

Status legend: [README.md](../README.md#status-legend).

## 1. Scope

**Included:** authorised garages and vehicle test centres near the user or in a
chosen town, a filter by repair type, details, call, navigation and Google Maps.

**Not included:** ratings and opening hours, favourites, search by name, a link
to maintenance records, a filter by the user's vehicle, a map in the app and
booking.

**Depends on:** no other feature. It works without a vehicle.

## 2. Screens

| Screen | File |
|---|---|
| GRF-SCR-01 list | `presentation/garage_finder_screen.dart`, `presentation/town_picker_screen.dart` |
| GRF-SCR-02 details | `presentation/garage_details_screen.dart` |

Opened from Services ([navigation.md](../architecture/navigation.md)).

## 3. Implementation

- **Distance.** The dataset has no coordinates, so the distance is measured in
  a straight line to the centre of the town, and shown in whole kilometres.
- **Location.** Asked for in use only, after an explanation, and approximate
  only (`ACCESS_COARSE_LOCATION`). It is used on the device and is not stored
  or sent. Limit: 15 s. When it is denied or off, the user chooses a town.
- **Other apps.** The dialer opens with the number and does not call. Waze and
  Google Maps open through web links, which fall back to the browser. The
  business's address goes to them, never the user's location.

## 4. Data

`assets/data/garages.json`, bundled with the app: 4,804 garages and 66 test
centres in 398 towns, data of 28/12/2026. Nothing is stored in Firestore.

| Source | Used for | Licence |
|---|---|---|
| Ministry of Transport, `musachim` on data.gov.il | Businesses | CC-BY |
| OpenStreetMap | Town centres | ODbL; credit shown in the app |

## 5. Tests

| File | Covers |
|---|---|
| `test/features/garage_finder/garage_data_test.dart` | The bundled file, sorting, filters, links |
| `test/features/garage_finder/garage_finder_flow_test.dart` | Screens by acceptance criterion, languages, themes, 2× text, accessibility |

On 28/12/2026 `flutter analyze` was clean and `flutter test` passed (1,210 tests).

Checked by hand on 28/12/2026, Pixel 8 emulator (Android API 37), Hebrew:

| Check | Result |
|---|---|
| Explanation before the system's question; refusing it | Towns, explanation and settings button |
| Permission given outside the app, then back | The search for the location starts by itself |
| No location within 15 s; Google's accuracy dialog declined | Message, retry and "choose a town" |
| "Near me" with a simulated system location in Tiberias | Tiberias first, with distances. Run on a trial build that read Android's location service directly; the final build reads it through Google |
| Town, two repair types, test centres, in airplane mode | Pass |
| Call | The dialer opens with the number; no call starts |
| Google Maps search | Found the chosen test centre |
| Google Maps route | Maps opened its route screen; the destination was not seen behind its permission question |
| Waze, not installed | Opens in the browser |
| Google Maps in airplane mode | "Internet needed" message |

## 6. Setup and operations

Before every release, refresh the data and run the tests:

```
dart run tool/build_garages.dart
```

The tool stops when the structure of the dataset changed or a town has no
centre. Add a missing town to `tool/garage_finder/towns.tsv`.

## 7. Decisions

| # | Decision | Why |
|---|---|---|
| D1 | Approximate location only | The distance is to the town centre, so an exact location adds nothing |
| D2 | 43 businesses without a town in the dataset are left out | They cannot be placed or found by town |
| D3 | Below one kilometre: "Less than 1 km" | "About 0 km" is misleading |
| D4 | The PO box (in 1,577 addresses) is left out of the links to Waze and Google Maps; the app shows the full address (approved 28/12/2026) | Mail arrives there, not customers. Google Maps found only a partial match for an address that is only a PO box |

## 8. Known limitations

- A business may have closed or moved since the date of the data.
- On Android an approximate location needs Google's "Location Accuracy". When it
  is off, Google's dialog offers to turn it on; a user who declines gets
  "couldn't find your location" and can choose a town.
- 199 addresses are only a PO box, so navigation leads to the town. An address
  with a street and an industrial area may still give several results in Google
  Maps (seen with one address in Tiberias).
- Not checked yet: "near me" with a real location, a physical phone, the
  installed Waze app, TalkBack, and the 3 s loading target (NFR-01).
- iOS is configured but was not built.

## 9. Requirement status

| Requirements | Status |
|---|---|
| GRF-FR-01 – GRF-FR-15 | ✅ Implemented; device checks in §8 are open |
| GRF-AC-01 – GRF-AC-20 | Automated tests with a simulated location and simulated links, except AC-17 (below) |
| GRF-AC-17 (location is not sent to CarCare or stored) | By code review: the location stays in the memory of `GarageFinderController`. Network traffic and storage were not inspected on a device |

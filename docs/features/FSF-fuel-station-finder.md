# Fuel Station Finder (FSF)

| | |
|---|---|
| Feature ID | `FSF` |
| Status | 🟡 Implemented; some device checks are open (§8) |
| Feature PRD | `CarCare_PRD_FuelStationFinder_v1.0.docx`, based on main PRD V1.3 |
| Responsible | Selen Amasha |
| Code | `lib/features/station_finder/`, `lib/shared/location/`, `lib/shared/widgets/` (`nearby_page.dart`, `town_picker.dart`, `map_parts.dart`, `open_links.dart`), `tool/build_stations.dart` |
| Last checked | 30/12/2026, branch `feature/fuel-station-finder` |

Status legend: [README.md](../README.md#status-legend).

## 1. Scope

**Included:** fuel stations and public charging sites near the user or in a
chosen town, on a map and in a list; filters by company and fast charging;
navigation with Waze or Google Maps, and a Google Maps search.

**Not included** (PRD §3.2): prices, opening hours, ratings, whether a charging
point is free, fuel types, connector types and power, logging a refuel from a
station, favourites, route planning and payment.

**Depends on:** the selected vehicle's type (GAR), only for the kind shown
first. It works without a vehicle.

## 2. Screens

| Screen | File |
|---|---|
| FSF-SCR-01 fuel and charging | `presentation/station_finder_screen.dart`, `station_map.dart`, `company_filter_sheet.dart` |

Opened from Services ([navigation.md](../architecture/navigation.md)).

## 3. Implementation

- **Shared with Garage Finder.** Location, permission and town choice are in
  `NearbyController` and `NearbyPage`, used by both features.
- **Map.** `flutter_map` with OpenStreetMap tiles;
  `flutter_map_marker_cluster` groups close markers. The map stays in place
  while the list scrolls. After three failed tiles in a row a message with
  "try again" replaces it; the list keeps working.
- **Location.** In use only, after an explanation. It stays in the memory of
  the controller. Limit: 15 s. The map tiles requested from OpenStreetMap
  show it the area being viewed.
- **Distance.** In a straight line, from the user or from the town centre, and
  labelled so.

## 4. Data

`assets/data/stations.json`, bundled with the app. Nothing is stored in
Firestore, and the app does not contact data.gov.il.

| Source | Used for | Date | Shown |
|---|---|---|---|
| Ministry of Energy, `gas-station` on data.gov.il | Fuel stations | 01/12/2025 | 1,253 of 1,255 (2 have no position) |
| Ministry of Transport, `agg_charge_stations` on data.gov.il | Charging sites | 19/03/2026 | 2,235 of 2,261 (26 are for authorised users only) |
| OpenStreetMap | 423 town centres | | ODbL; credit shown in the app |

Fuel station positions are converted from the Israel TM grid to WGS84. Against
about 990 matching stations in OpenStreetMap the median difference is 15 m; for the
dataset's own latitude and longitude it is 77 m.

## 5. Tests

| File | Covers |
|---|---|
| `test/features/station_finder/station_data_test.dart` | The bundled file, sorting, filters, links |
| `test/features/station_finder/station_finder_flow_test.dart` | The screen by acceptance criterion, languages, themes, 2× text, accessibility |

On 30/12/2026 `flutter analyze` was clean and `flutter test` passed (1,575 tests).

Checked by hand on 30/12/2026, Pixel 8 emulator (Android API 37), Hebrew,
petrol vehicle:

| Check | Result |
|---|---|
| Opened from Services | Fuel only is selected |
| "Near me" with a simulated location in Tiberias (approximate permission) | Nearest first, with distances |
| No location within 15 s | Message, retry and "choose a town" |
| Town (Tiberias) | Map on the town, distances from its centre |
| Choice in the list and on the map | Marker and list item both marked, with the actions |
| Fast charging only | Only sites with a fast point |
| Airplane mode | Message instead of the map; list, filter and town work; links show "internet needed" |
| Navigation with Google Maps | Its route screen opens with the station as destination |
| Navigation with Waze, not installed | Opens in the browser |
| Map zoomed out to the whole world with a chosen station | Showed an error box at first (duplicate marker key). Fixed: a test repeats the case; on the emulator the map was zoomed out fully without the error |

## 6. Setup and operations

Before every release, download `AGG_CHARGE_STATIONS_SHP` from data.gov.il in a
browser, then:

```
dart run tool/build_stations.dart --charging <zip>
```

The tool stops, and keeps the previous file, when the structure of a dataset
changed or the zip is not the version published now.

## 7. Decisions

| # | Decision | Why |
|---|---|---|
| D1 | Precise location is requested (approved) | Stations have exact positions. Approximate permission also works |
| D2 | Spellings of one company are merged: דור-אלון, LishatechCPW, ZenEvCEP (approved) | One entry per company in the filter |
| D3 | `flutter_map_marker_cluster` added (approved) | Grouping required by FR-04 |
| D4 | A station chosen on the map moves to the top of the list while chosen; one chosen in the list stays in place | It may be far down the list |
| D5 | The sources are shown above the list and at its end | The list is long |
| D6 | Companies are sorted by their number of stations | The common ones come first |

## 8. Known limitations

- A station may have closed or moved since the date of the data.
- OpenStreetMap's public tiles are allowed only for light use.
- Not checked on a device: a physical phone, the precise-location question,
  refusing the permission, the installed Waze app, the Google Maps search
  button, TalkBack, and the 3 s loading target (NFR-01).
- iOS was not built.

## 9. Requirement status

| Requirements | Status |
|---|---|
| FSF-FR-01 – FSF-FR-15 | ✅ Implemented; device checks in §8 are open |
| FSF-AC-01 – FSF-AC-23 | Automated tests with a simulated location and simulated links, except AC-17 (below) |
| FSF-AC-17 (location is not sent to CarCare or stored) | By code review. Network traffic and storage were not inspected on a device |

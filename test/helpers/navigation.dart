import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens an entry of the main navigation the way a user does: the page or
/// list that holds [entry] first, then the entry itself.
///
/// * `dashboard.*` – Home
/// * `myCar.*` – My car
/// * `services.*` – Services
/// * `add.*` – the Add list
/// * `accountSettings` – My account
/// * `garage` – My Garage, from the vehicle's name or, without an active
///   vehicle, from the empty state
Future<void> openFromNav(WidgetTester tester, String entry) async {
  Finder key(String value) => find.byKey(Key(value));
  final page = switch (entry.split('.').first) {
    'dashboard' || 'garage' => 'nav.home',
    'myCar' => 'nav.myCar',
    'services' => 'nav.services',
    'add' => 'nav.add',
    'accountSettings' => 'nav.account',
    _ => throw ArgumentError.value(entry, 'entry'),
  };
  await _tapVisible(tester, key(page));
  if (entry == 'accountSettings') return;
  if (entry == 'garage') {
    if (key('vehicleSwitcher.open').evaluate().isEmpty) {
      return _tapVisible(tester, key('noVehicle.garage'));
    }
    await _tapVisible(tester, key('vehicleSwitcher.open'));
    return _tapVisible(tester, key('vehicleSwitcher.garage'));
  }
  await _tapVisible(tester, key(entry));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

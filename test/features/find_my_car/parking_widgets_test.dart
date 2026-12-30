// The live countdown of Find My Car. Traceability: FMC-FR-08, FMC §8.5.
import 'package:car_care/app/theme.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/presentation/parking_texts.dart';
import 'package:car_care/features/find_my_car/presentation/parking_widgets.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  final start = DateTime(2026, 12, 29, 17);
  ParkingSpot spot(Duration? length) => ParkingSpot(
    savedAt: start,
    note: 'B14',
    endTime: length == null ? null : start.add(length),
  );

  test(
    'the countdown: hours only when there are any; from a day, words',
    () async {
      final l10n = await l10nFor(const Locale('en'));
      String text(Duration d) =>
          l10n.parkingCountdown(d).replaceAll(RegExp('[\u2066\u2069]'), '');
      expect(text(const Duration(hours: 1, minutes: 4, seconds: 7)), '1:04:07');
      expect(text(const Duration(minutes: 24, seconds: 37)), '24:37');
      expect(text(const Duration(seconds: 9)), '00:09');
      expect(text(const Duration(milliseconds: 200)), '00:01');
      expect(text(const Duration(hours: 23, minutes: 59)), '23:59:00');
      expect(text(const Duration(hours: 26)), '26 h 0 min');
    },
  );

  test('the part of the time remaining', () {
    final s = spot(const Duration(hours: 2));
    double at(Duration d) => ParkingTimeStatus.remainingShare(s, start.add(d));
    expect(at(Duration.zero), 1);
    expect(at(const Duration(minutes: 90)), 0.25);
    expect(at(const Duration(hours: 3)), 0);
    // A device clock behind the server's.
    expect(at(const Duration(minutes: -5)), 1);
  });

  testWidgets('counts down each second, then says the time has ended', (
    tester,
  ) async {
    var now = start;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Locale('en')),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: ParkingTicker(
            spot: spot(const Duration(seconds: 3)),
            clock: () => now,
            builder: (context, now) => ParkingTimeStatus(
              spot: spot(const Duration(seconds: 3)),
              now: now,
              keyPrefix: 'p.',
            ),
          ),
        ),
      ),
    );
    Future<void> second() async {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.textContaining('00:03'), findsOneWidget);
    await second();
    expect(find.textContaining('00:02'), findsOneWidget);
    await second();
    expect(find.textContaining('00:01'), findsOneWidget);
    await second();
    expect(find.byKey(const Key('p.Ended')), findsOneWidget);
    expect(find.byKey(const Key('p.TimeLeft')), findsNothing);
    expect(find.text('Parking time has ended'), findsOneWidget);
  });
}

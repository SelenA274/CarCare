// SCR-13 account settings: profile and display name (FR-004), language and
// notification status, sign-out, and account deletion (FR-005).
import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

class _FakeUserRecord implements UserRecordStore {
  DataFailure? failure;
  final List<String> deleted = [];

  @override
  Future<void> delete(String ownerId) async {
    if (failure != null) throw DataException(failure!);
    deleted.add(ownerId);
  }
}

const _uid = 'u1';

void main() {
  late FakeAuthRepository auth;
  late FakeVehicleRepository vehicles;
  late _FakeUserRecord record;
  late FakeUserSettings settings;
  late AppLocalizations he;

  setUpAll(() async => he = await l10nFor(const Locale('he')));

  setUp(() {
    auth = FakeAuthRepository(initialUser: const AuthUser(uid: _uid))
      ..displayName = 'Dana';
    vehicles = FakeVehicleRepository(
      initial: [
        testVehicle(id: 'v1', ownerId: _uid),
        testVehicle(id: 'v2', ownerId: _uid, status: VehicleStatus.archived),
      ],
    );
    record = _FakeUserRecord();
    settings = FakeUserSettings();
  });

  AccountDeletionController controller() => AccountDeletionController(
    auth: auth,
    vehicles: vehicles,
    userRecord: record,
  );

  group('FR-005 account deletion', () {
    test(
      'deletes the user record, every vehicle and then the account',
      () async {
        final c = controller();
        expect(await c.delete(ownerId: _uid, password: 'secret1'), isTrue);
        expect(record.deleted, [_uid]);
        expect(vehicles.all, isEmpty); // active and archived
        expect(auth.deleteCalls, 1);
        expect(auth.currentUser, isNull);
      },
    );

    test('a wrong password deletes nothing', () async {
      final c = controller();
      expect(await c.delete(ownerId: _uid, password: 'wrong'), isFalse);
      expect(c.failure, AccountDeletionFailure.wrongPassword);
      expect(record.deleted, isEmpty);
      expect(vehicles.all, hasLength(2));
      expect(auth.deleteCalls, 0);
    });

    test(
      'a failed data step never reports success and keeps the account',
      () async {
        vehicles.deleteFailure = DataFailure.network;
        final c = controller();
        expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
        expect(c.failure, AccountDeletionFailure.network);
        expect(auth.deleteCalls, 0);
        expect(auth.currentUser, isNotNull);
      },
    );

    test('a refused user record stops before any vehicle is deleted', () async {
      record.failure = DataFailure.permissionDenied;
      final c = controller();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(c.failure, AccountDeletionFailure.failed);
      expect(vehicles.all, hasLength(2));
      expect(auth.deleteCalls, 0);
    });

    test('the vehicles are read from the server; when that read fails, the '
        'account is kept', () async {
      vehicles.fetchFailure = DataFailure.network;
      final c = controller();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(c.failure, AccountDeletionFailure.network);
      expect(vehicles.fetchCalls, 1);
      expect(vehicles.deleteCalls, 0);
      expect(vehicles.all, hasLength(2));
      expect(auth.deleteCalls, 0);
      expect(auth.currentUser, isNotNull);

      // Repeating the deletion with a connection completes it.
      vehicles.fetchFailure = null;
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isTrue);
      expect(vehicles.all, isEmpty);
      expect(auth.deleteCalls, 1);
    });

    test('a vehicle left marked as deleted by an interrupted run is '
        'finished too', () async {
      vehicles.deleteFailure = DataFailure.network;
      final c = controller();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(
        vehicles.all.where((v) => v.status == VehicleStatus.deleted),
        isNotEmpty,
      );
      vehicles.deleteFailure = null;
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isTrue);
      expect(vehicles.all, isEmpty);
      expect(auth.deleteCalls, 1);
    });

    test('a failed account deletion is reported as a failure', () async {
      auth.deleteFailure = AuthFailure.network;
      final c = controller();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(c.failure, AccountDeletionFailure.network);
    });
  });

  Future<void> openSettings(WidgetTester tester) async {
    await pumpCarCareApp(
      tester,
      repository: auth,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        userRecord: record,
        settings: settings,
      ),
    );
    await openFromNav(tester, 'accountSettings');
  }

  // The page is built lazily: scroll until the button exists.
  Future<void> scrollToDelete(WidgetTester tester) async {
    final delete = find.byKey(const Key('accountSettings.delete'));
    await tester.scrollUntilVisible(
      delete,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
  }

  group('FR-039 home electricity tariff', () {
    Future<void> tap(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('set, change and remove it', (tester) async {
      await openSettings(tester);
      expect(find.text(he.homeTariffNotSet), findsOneWidget);
      await tap(tester, 'accountSettings.tariff');
      expect(find.byKey(const Key('homeTariff.remove')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('homeTariff.price')),
        '0.6402',
      );
      await tap(tester, 'homeTariff.save');
      expect(settings.homeTariff, 6402);
      expect(find.text(he.homeTariffSaved), findsOneWidget);
      expect(find.textContaining('0.6402'), findsOneWidget);

      await tap(tester, 'accountSettings.tariff');
      expect(find.widgetWithText(TextFormField, '0.6402'), findsOneWidget);
      await tap(tester, 'homeTariff.cancel');
      expect(settings.saveCalls, 1);

      await tap(tester, 'accountSettings.tariff');
      await tap(tester, 'homeTariff.remove');
      expect(settings.homeTariff, isNull);
      expect(find.text(he.homeTariffNotSet), findsOneWidget);
    });

    testWidgets('a failed load is said and can be repeated', (tester) async {
      settings
        ..homeTariff = 6402
        ..fetchFailure = DataFailure.network;
      await openSettings(tester);
      expect(find.text(he.homeTariffLoadFailed), findsOneWidget);
      settings.fetchFailure = null;
      await tap(tester, 'accountSettings.tariff');
      expect(find.byKey(const Key('homeTariff.dialog')), findsNothing);
      expect(find.textContaining('0.6402'), findsOneWidget);
    });
  });

  group('FR-004 account settings screen', () {
    testWidgets('shows the email and saves a new display name', (tester) async {
      await openSettings(tester);
      expect(find.text(he.accountSettingsTitle), findsOneWidget);
      expect(find.text('owner@example.com'), findsOneWidget);
      expect(find.text('Dana'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('accountSettings.displayName')),
        '  Dana Levi ',
      );
      await tester.tap(find.byKey(const Key('accountSettings.saveName')));
      await tester.pumpAndSettle();
      expect(auth.displayName, 'Dana Levi');
      expect(find.text(he.accountDisplayNameSaved), findsOneWidget);
    });

    testWidgets('a name over 50 characters is rejected next to the field', (
      tester,
    ) async {
      await openSettings(tester);
      await tester.enterText(
        find.byKey(const Key('accountSettings.displayName')),
        'x' * 51,
      );
      await tester.tap(find.byKey(const Key('accountSettings.saveName')));
      await tester.pumpAndSettle();
      expect(find.text(he.accountDisplayNameTooLong), findsOneWidget);
      expect(auth.displayName, 'Dana');
    });

    testWidgets('the language can be changed here', (tester) async {
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('accountSettings.language.en')));
      await tester.pumpAndSettle();
      final en = await l10nFor(const Locale('en'));
      expect(find.text(en.accountSettingsTitle), findsOneWidget);
    });

    testWidgets('sign-out from settings returns to the sign-in screen', (
      tester,
    ) async {
      await openSettings(tester);
      await tester.ensureVisible(
        find.byKey(const Key('accountSettings.signOut')),
      );
      await tester.tap(find.byKey(const Key('accountSettings.signOut')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signOut.confirm')));
      await tester.pumpAndSettle();
      expect(auth.currentUser, isNull);
      expect(find.text(he.accountSettingsTitle), findsNothing);
    });

    testWidgets('deletion shows its impact, needs the password and reports '
        'a wrong one', (tester) async {
      await openSettings(tester);
      await scrollToDelete(tester);
      await tester.tap(find.byKey(const Key('accountSettings.delete')));
      await tester.pumpAndSettle();
      expect(find.text(he.accountDeleteBody), findsOneWidget);
      final confirm = find.byKey(const Key('accountDelete.confirm'));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('accountDelete.password')),
        'wrong',
      );
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text(he.accountDeleteWrongPassword), findsOneWidget);
      expect(vehicles.all, hasLength(2));
      expect(auth.currentUser, isNotNull);
    });

    testWidgets('a confirmed deletion removes everything and signs out', (
      tester,
    ) async {
      await openSettings(tester);
      await scrollToDelete(tester);
      await tester.tap(find.byKey(const Key('accountSettings.delete')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('accountDelete.password')),
        'secret1',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('accountDelete.confirm')));
      await tester.pumpAndSettle();
      expect(find.text(he.accountDeleted), findsOneWidget);
      expect(vehicles.all, isEmpty);
      expect(auth.currentUser, isNull);
      expect(find.text(he.accountSettingsTitle), findsNothing);
    });

    testWidgets('without a user record store deletion is not offered', (
      tester,
    ) async {
      await pumpCarCareApp(
        tester,
        repository: auth,
        garageServices: fakeGarageServices(vehicles: vehicles),
      );
      await openFromNav(tester, 'accountSettings');
      expect(find.byKey(const Key('accountSettings.delete')), findsNothing);
    });
  });
}

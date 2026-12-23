// Widget tests of SCR-02, SCR-03, SCR-04 and SCR-05 with in-memory fakes.
// Traceability: GAR-AC-01 … GAR-AC-08, GAR-AC-10, GAR-AC-12, GAR-AC-14 and
// GAR-AC-15 (type change; the records are in records_flows_test) (AC-04 only
// for the parts F1 owns; AC-09/AC-11 are covered by the emulator tests).
import 'dart:async';

import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/features/vehicles/presentation/vehicle_details_screen.dart';
import 'package:car_care/features/vehicles/presentation/vehicle_form_screen.dart';
import 'package:car_care/features/vehicles/presentation/vehicle_list_screen.dart';
import 'package:car_care/features/vehicles/presentation/vehicle_messages.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_files.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  late AppLocalizations he;
  late FakeAuthRepository auth;
  late FakeVehicleRepository vehicles;
  late FakeFileStore files;
  late FakeAttachmentPicker picker;

  setUpAll(() async => he = await l10nFor(const Locale('he')));

  setUp(() {
    auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
    vehicles = FakeVehicleRepository();
    files = FakeFileStore();
    picker = FakeAttachmentPicker();
  });

  tearDown(() async {
    await auth.dispose();
    await vehicles.dispose();
  });

  Future<void> start(WidgetTester tester, {bool withFileStore = true}) =>
      pumpCarCareApp(
        tester,
        repository: auth,
        garageServices: fakeGarageServices(
          vehicles: vehicles,
          fileStore: files,
          withFileStore: withFileStore,
          picker: picker,
        ),
      );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // A focused text field keeps itself on screen; release the focus as a
    // user closing the keyboard would, so the target can be scrolled to.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String key, String text) async {
    final field = find.byKey(Key('vehicleForm.$key'));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
  }

  /// Chooses [item] in the dropdown vehicleForm.[key].
  Future<void> choose(WidgetTester tester, String key, String item) async {
    await tap(tester, find.byKey(Key('vehicleForm.$key')));
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  Finder formField(String key) => find.byKey(Key('vehicleForm.$key'));

  Future<void> openAddForm(WidgetTester tester) async {
    await tap(tester, find.byKey(const Key('dashboard.addVehicle')));
    expect(find.byType(VehicleFormScreen), findsOneWidget);
  }

  Future<void> openList(WidgetTester tester) async {
    await tap(tester, find.byKey(const Key('dashboard.myVehicles')));
    expect(find.byType(VehicleListScreen), findsOneWidget);
  }

  Future<void> openMenuAction(
    WidgetTester tester,
    String vehicleId,
    String action,
  ) async {
    await tap(
      tester,
      find.descendant(
        of: find.byKey(Key('garage.vehicle.$vehicleId')),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await tap(tester, find.byKey(Key('vehicleMenu.$action')));
  }

  group('SCR-02 dashboard', () {
    testWidgets('AC-01: no vehicle shows the empty state with an enabled '
        '"Add vehicle"', (tester) async {
      await start(tester);
      expect(find.byKey(const Key('dashboard.emptyState')), findsOneWidget);
      expect(find.text(he.dashboardEmptyTitle), findsOneWidget);
      await openAddForm(tester);
    });

    testWidgets('only archived vehicles: the dashboard says there is no '
        'active vehicle', (tester) async {
      vehicles = FakeVehicleRepository(
        initial: [testVehicle(status: VehicleStatus.archived)],
      );
      await start(tester);
      expect(find.text(he.dashboardNoActiveTitle), findsOneWidget);
    });

    testWidgets('shows the selected vehicle and switches between active '
        'vehicles (GAR-FR-04)', (tester) async {
      vehicles = FakeVehicleRepository(
        initial: [
          testVehicle(id: 'a', make: 'Toyota', model: 'Corolla'),
          testVehicle(
            id: 'b',
            make: 'Kia',
            model: 'Niro',
            createdAt: DateTime(2025, 6, 1),
          ),
        ],
      );
      await start(tester);
      final card = find.byKey(const Key('dashboard.selectedVehicle'));
      expect(
        find.descendant(of: card, matching: find.text('Toyota Corolla')),
        findsOneWidget,
      );

      await tap(tester, find.byKey(const Key('dashboard.vehicleSelector')));
      await tap(tester, find.text('Kia Niro (2020)').last);
      expect(
        find.descendant(of: card, matching: find.text('Kia Niro')),
        findsOneWidget,
      );
    });

    testWidgets('a loading failure shows a message and retry', (tester) async {
      vehicles.watchFailure = DataFailure.network;
      await start(tester);
      expect(find.byKey(const Key('garage.loadError')), findsOneWidget);

      vehicles.watchFailure = null;
      await tap(tester, find.byKey(const Key('garage.retry')));
      expect(find.byKey(const Key('dashboard.emptyState')), findsOneWidget);
    });
  });

  group('SCR-04 add / edit', () {
    testWidgets('required fields are marked in advance (GAR-FR-02)', (
      tester,
    ) async {
      await start(tester);
      await openAddForm(tester);
      expect(find.text(he.vehicleFormRequiredNote), findsOneWidget);
      expect(find.text('${he.vehicleMakeLabel} *'), findsOneWidget);
      expect(find.text('${he.vehicleModelLabel} *'), findsOneWidget);
      expect(find.text('${he.vehicleYearLabel} *'), findsOneWidget);
      expect(find.text('${he.vehicleTypeLabel} *'), findsOneWidget);
      expect(find.text('${he.vehicleLicensePlateLabel} *'), findsNothing);
    });

    testWidgets('AC-03: missing required fields are marked and nothing is '
        'saved', (tester) async {
      await start(tester);
      await openAddForm(tester);
      await tap(tester, find.byKey(const Key('vehicleForm.save')));

      expect(find.text(he.vehicleMakeRequired), findsOneWidget);
      expect(find.text(he.vehicleModelRequired), findsOneWidget);
      expect(find.text(he.vehicleYearRequired), findsOneWidget);
      expect(find.text(he.vehicleTypeRequired), findsOneWidget);
      expect(vehicles.createCalls, 0);
      expect(find.byType(VehicleFormScreen), findsOneWidget);
    });

    testWidgets('AC-05: a negative mileage is rejected next to the field', (
      tester,
    ) async {
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      await fill(tester, 'odometer', '-5');
      await tap(tester, find.byKey(const Key('vehicleForm.save')));

      expect(find.text(he.vehicleOdometerNegative), findsOneWidget);
      expect(vehicles.createCalls, 0);
    });

    testWidgets('GAR-FR-13: exactly five types, without "not specified"', (
      tester,
    ) async {
      await start(tester);
      await openAddForm(tester);
      await tap(tester, formField('type'));
      final items = tester
          .widgetList<DropdownMenuItem<VehicleType>>(
            find.byType(DropdownMenuItem<VehicleType>),
          )
          .map((i) => i.value)
          .toSet();
      expect(items, VehicleType.values.toSet());
      for (final name in [
        he.vehicleTypePetrol,
        he.vehicleTypeDiesel,
        he.vehicleTypeHybrid,
        he.vehicleTypePlugInHybrid,
        he.vehicleTypeElectric,
      ]) {
        expect(find.text(name), findsWidgets, reason: name);
      }
    });

    testWidgets('GAR-FR-13: the type decides which extra field is asked for', (
      tester,
    ) async {
      await start(tester);
      await openAddForm(tester);
      expect(formField('powertrain'), findsNothing);
      expect(formField('battery'), findsNothing);
      for (final (name, powertrain, battery) in [
        (he.vehicleTypePetrol, false, false),
        (he.vehicleTypeDiesel, false, false),
        (he.vehicleTypeHybrid, true, false),
        (he.vehicleTypePlugInHybrid, true, false),
        (he.vehicleTypeElectric, false, true),
      ]) {
        await choose(tester, 'type', name);
        expect(
          formField('powertrain'),
          powertrain ? findsOneWidget : findsNothing,
          reason: name,
        );
        expect(
          formField('battery'),
          battery ? findsOneWidget : findsNothing,
          reason: name,
        );
      }
    });

    testWidgets('AC-14: both hybrid types are saved only with a powertrain', (
      tester,
    ) async {
      for (final (type, name) in [
        (VehicleType.hybrid, he.vehicleTypeHybrid),
        (VehicleType.plugInHybrid, he.vehicleTypePlugInHybrid),
      ]) {
        vehicles = FakeVehicleRepository();
        await start(tester);
        await openAddForm(tester);
        await fill(tester, 'make', 'Toyota');
        await fill(tester, 'model', 'Prius');
        await fill(tester, 'year', '2023');
        await choose(tester, 'type', name);
        expect(find.text('${he.vehiclePowertrainLabel} *'), findsOneWidget);
        await tap(tester, formField('save'));
        expect(find.text(he.vehiclePowertrainRequired), findsOneWidget);
        expect(vehicles.createCalls, 0);

        await choose(tester, 'powertrain', he.powertrainElectricDiesel);
        await tap(tester, formField('save'));
        final saved = vehicles.all.single.details;
        expect(saved.vehicleType, type);
        expect(saved.powertrain, Powertrain.electricDiesel);
        expect(find.text(he.powertrainElectricDiesel), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('battery capacity of an electric vehicle: optional, but a '
        'given value must be valid', (tester) async {
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Kia');
      await fill(tester, 'model', 'EV6');
      await fill(tester, 'year', '2024');
      await choose(tester, 'type', he.vehicleTypeElectric);
      for (final (text, message) in [
        ('0', he.vehicleBatteryNotPositive),
        ('-5', he.vehicleBatteryNotPositive),
        ('7..4', he.vehicleBatteryInvalid),
        ('1001', he.vehicleBatteryTooLarge),
      ]) {
        await fill(tester, 'battery', text);
        await tap(tester, formField('save'));
        expect(find.text(message), findsOneWidget, reason: text);
      }
      expect(vehicles.createCalls, 0);

      await fill(tester, 'battery', '77.4');
      await tap(tester, formField('save'));
      expect(vehicles.all.single.details.batteryCapacityKwh, 77.4);
      expect(find.text(he.formatBatteryCapacity(77.4)), findsOneWidget);
    });

    testWidgets('an electric vehicle can be saved without a battery '
        'capacity', (tester) async {
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Kia');
      await fill(tester, 'model', 'EV6');
      await fill(tester, 'year', '2024');
      await choose(tester, 'type', he.vehicleTypeElectric);
      await tap(tester, formField('save'));
      expect(vehicles.all.single.details.batteryCapacityKwh, isNull);

      await tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      expect(
        find.descendant(
          of: find.byKey(const Key('vehicleDetails.battery')),
          matching: find.text(he.vehicleNotSpecified),
        ),
        findsOneWidget,
      );
    });

    testWidgets('changing the type keeps typed values in the open form, and '
        'saves only those that apply', (tester) async {
      vehicles = FakeVehicleRepository(
        initial: [
          testVehicle(
            vehicleType: VehicleType.electric,
            batteryCapacityKwh: 60,
          ),
        ],
      );
      await start(tester);
      await tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      await tap(tester, find.byKey(const Key('vehicleDetails.menu')));
      await tap(tester, find.byKey(const Key('vehicleMenu.edit')));
      expect(
        find.descendant(of: formField('battery'), matching: find.text('60')),
        findsOneWidget,
      );
      await choose(tester, 'type', he.vehicleTypePetrol);
      expect(formField('battery'), findsNothing);
      await choose(tester, 'type', he.vehicleTypeElectric);
      expect(
        find.descendant(of: formField('battery'), matching: find.text('60')),
        findsOneWidget,
      );
      await choose(tester, 'type', he.vehicleTypeHybrid);
      await choose(tester, 'powertrain', he.powertrainElectricPetrol);
      await tap(tester, formField('save'));

      final saved = vehicles.all.single.details;
      expect(saved.vehicleType, VehicleType.hybrid);
      expect(saved.powertrain, Powertrain.electricPetrol);
      expect(saved.batteryCapacityKwh, isNull);
      expect(vehicles.createCalls, 0);
    });

    // QA UX-01 (15/12/2026): after choosing a date, the mileage field got
    // focus back and the keyboard covered the form.
    testWidgets('choosing a date does not reopen the keyboard', (tester) async {
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'odometer', '50000');
      expect(tester.testTextInput.isVisible, isTrue);

      final insurance = find.byKey(const Key('vehicleForm.insuranceExpiry'));
      await tester.ensureVisible(insurance);
      await tester.pumpAndSettle();
      await tester.tap(insurance);
      await tester.pumpAndSettle();
      final ok = MaterialLocalizations.of(
        tester.element(find.byType(DatePickerDialog)),
      ).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('AC-02: make, model, year and type are enough; the vehicle '
        'appears on the dashboard only after it was saved', (tester) async {
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      await tap(tester, find.byKey(const Key('vehicleForm.save')));

      expect(find.byType(VehicleFormScreen), findsNothing);
      expect(find.byKey(const Key('vehicle.saved')), findsOneWidget);
      expect(find.text('Toyota Corolla'), findsOneWidget);
      final saved = vehicles.all.single;
      expect(saved.ownerId, 'u1');
      expect(saved.details.licensePlate, isNull);
      expect(saved.details.vehicleType, VehicleType.petrol);
    });

    testWidgets('AC-10: a network failure is shown as not saved, keeps the '
        'form and allows retry', (tester) async {
      vehicles.createFailure = DataFailure.network;
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      await fill(tester, 'plate', '12-345-67');
      await tap(tester, find.byKey(const Key('vehicleForm.save')));

      expect(find.byType(VehicleFormScreen), findsOneWidget);
      expect(
        find.text(he.vehicleSaveFailed(he.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(find.byKey(const Key('vehicle.saved')), findsNothing);
      expect(find.text('Toyota'), findsOneWidget);
      expect(find.text('12-345-67'), findsOneWidget);
      expect(vehicles.all, isEmpty);

      vehicles.createFailure = null;
      await tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(find.byType(VehicleFormScreen), findsNothing);
      expect(vehicles.all, hasLength(1));
    });

    testWidgets('while saving, the button shows progress and ignores taps '
        '(GAR-NFR-05)', (tester) async {
      final gate = Completer<void>();
      vehicles.gate = gate;
      await start(tester);
      await openAddForm(tester);
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      final save = find.byKey(const Key('vehicleForm.save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      await tester.tap(save, warnIfMissed: false);
      await tester.pump();
      expect(
        find.descendant(
          of: save,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(vehicles.createCalls, 1);
      expect(vehicles.all, hasLength(1));
    });

    testWidgets('AC-06: camera denied shows a message offering the gallery; '
        'an upload failure saves nothing and offers retry', (tester) async {
      await start(tester);
      await openAddForm(tester);

      picker.failure = DataFailure.cameraUnavailable;
      await tap(tester, find.byKey(const Key('vehicleForm.takePhoto')));
      expect(find.text(he.dataErrorCamera), findsOneWidget);

      picker
        ..failure = null
        ..result = testPngAttachment();
      await tap(tester, find.byKey(const Key('vehicleForm.chooseFromGallery')));
      expect(find.text(he.vehicleImagePending), findsOneWidget);

      files.uploadFailure = DataFailure.network;
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      await tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(
        find.text(he.vehicleImageUploadFailed(he.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(vehicles.all, isEmpty);

      files.uploadFailure = null;
      await tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(vehicles.all.single.imagePath, isNotNull);
    });

    testWidgets('without a camera only the gallery is offered (GAR-FR-07)', (
      tester,
    ) async {
      picker.supportsCamera = false;
      await start(tester);
      await openAddForm(tester);
      expect(find.byKey(const Key('vehicleForm.takePhoto')), findsNothing);
      expect(
        find.byKey(const Key('vehicleForm.chooseFromGallery')),
        findsOneWidget,
      );
    });

    testWidgets('without file storage, images are reported as unavailable '
        'and the vehicle can still be saved', (tester) async {
      await start(tester, withFileStore: false);
      await openAddForm(tester);
      expect(
        find.byKey(const Key('vehicleForm.imageUnavailable')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('vehicleForm.chooseFromGallery')),
        findsNothing,
      );
      await fill(tester, 'make', 'Toyota');
      await fill(tester, 'model', 'Corolla');
      await fill(tester, 'year', '2020');
      await choose(tester, 'type', he.vehicleTypePetrol);
      await tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(vehicles.all, hasLength(1));
    });
  });

  group('SCR-03 list and SCR-05 details', () {
    setUp(() {
      vehicles = FakeVehicleRepository(
        initial: [
          testVehicle(
            id: 'a',
            make: 'Toyota',
            model: 'Corolla',
            insuranceExpiry: DateTime(2027, 3, 1),
          ),
          testVehicle(
            id: 'b',
            make: 'Kia',
            model: 'Niro',
            status: VehicleStatus.archived,
            createdAt: DateTime(2025, 6, 1),
          ),
        ],
      );
    });

    testWidgets('Active and Archive tabs list the right vehicles '
        '(GAR-FR-03)', (tester) async {
      await start(tester);
      await openList(tester);
      expect(find.byKey(const Key('garage.vehicle.a')), findsOneWidget);
      expect(find.byKey(const Key('garage.vehicle.b')), findsNothing);

      await tap(tester, find.byKey(const Key('garage.tabArchived')));
      expect(find.byKey(const Key('garage.vehicle.b')), findsOneWidget);
      expect(find.byKey(const Key('garage.vehicle.a')), findsNothing);
    });

    testWidgets('AC-07: an archived vehicle moves to the Archive tab and '
        'only deletion is offered for it', (tester) async {
      await start(tester);
      await openList(tester);
      await openMenuAction(tester, 'a', 'archive');
      expect(find.byKey(const Key('archive.dialog')), findsOneWidget);
      await tap(tester, find.byKey(const Key('archive.confirm')));

      expect(find.byKey(const Key('archive.done')), findsOneWidget);
      expect(vehicles.byId('a')!.status, VehicleStatus.archived);
      expect(find.byKey(const Key('garage.vehicle.a')), findsNothing);

      await tap(tester, find.byKey(const Key('garage.tabArchived')));
      expect(find.byKey(const Key('garage.vehicle.a')), findsOneWidget);
      await tap(
        tester,
        find.descendant(
          of: find.byKey(const Key('garage.vehicle.a')),
          matching: find.byIcon(Icons.more_vert),
        ),
      );
      expect(find.byKey(const Key('vehicleMenu.delete')), findsOneWidget);
      expect(find.byKey(const Key('vehicleMenu.edit')), findsNothing);
      expect(find.byKey(const Key('vehicleMenu.archive')), findsNothing);
    });

    testWidgets('a failed archive is reported and changes nothing', (
      tester,
    ) async {
      vehicles.archiveFailure = DataFailure.network;
      await start(tester);
      await openList(tester);
      await openMenuAction(tester, 'a', 'archive');
      await tap(tester, find.byKey(const Key('archive.confirm')));
      expect(find.byKey(const Key('archive.error')), findsOneWidget);
      expect(find.byKey(const Key('archive.done')), findsNothing);
      expect(vehicles.byId('a')!.status, VehicleStatus.active);
      expect(find.byKey(const Key('garage.vehicle.a')), findsOneWidget);
    });

    testWidgets('a new result replaces the previous message', (tester) async {
      await start(tester);
      await openList(tester);
      await openMenuAction(tester, 'a', 'archive');
      await tap(tester, find.byKey(const Key('archive.confirm')));
      expect(find.byKey(const Key('archive.done')), findsOneWidget);
      await tap(tester, find.byKey(const Key('garage.tabArchived')));
      await openMenuAction(tester, 'a', 'delete');
      await tap(tester, find.byKey(const Key('delete.confirm')));
      expect(find.byKey(const Key('delete.done')), findsOneWidget);
      expect(find.byKey(const Key('archive.done')), findsNothing);
    });

    testWidgets('AC-08: cancelling deletes nothing; confirming deletes', (
      tester,
    ) async {
      await start(tester);
      await openList(tester);
      await openMenuAction(tester, 'a', 'delete');
      expect(find.text(he.deleteDialogBody), findsOneWidget);
      await tap(tester, find.byKey(const Key('dialog.cancel')));
      expect(vehicles.deleteCalls, 0);
      expect(vehicles.byId('a'), isNotNull);

      await openMenuAction(tester, 'a', 'delete');
      await tap(tester, find.byKey(const Key('delete.confirm')));
      expect(find.byKey(const Key('delete.done')), findsOneWidget);
      expect(vehicles.byId('a'), isNull);
      expect(find.byKey(const Key('garage.vehicle.a')), findsNothing);
    });

    testWidgets('a deletion that fails part-way is never reported as done '
        'and can be retried', (tester) async {
      vehicles.deleteFailure = DataFailure.network;
      await start(tester);
      await openList(tester);
      await openMenuAction(tester, 'a', 'delete');
      await tap(tester, find.byKey(const Key('delete.confirm')));

      expect(find.byKey(const Key('delete.failed')), findsOneWidget);
      expect(find.byKey(const Key('delete.done')), findsNothing);
      // Hidden while the deletion is pending.
      expect(find.byKey(const Key('garage.vehicle.a')), findsNothing);

      vehicles.deleteFailure = null;
      await tap(tester, find.byKey(const Key('delete.retry')));
      expect(find.byKey(const Key('delete.done')), findsOneWidget);
      expect(vehicles.byId('a'), isNull);
    });

    testWidgets('AC-04 (F1 part): details show the vehicle and its important '
        'dates', (tester) async {
      await start(tester);
      await tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      expect(find.byType(VehicleDetailsScreen), findsOneWidget);
      expect(find.text(he.vehicleDetailsSection), findsOneWidget);
      expect(find.text(he.vehicleDatesSection), findsOneWidget);
      expect(
        find.text(he.formatVehicleDate(DateTime(2027, 3, 1))),
        findsOneWidget,
      );
      expect(find.text(he.vehicleTypePetrol), findsOneWidget);
      expect(find.byKey(const Key('vehicleDetails.powertrain')), findsNothing);
      expect(find.byKey(const Key('vehicleDetails.battery')), findsNothing);
    });

    testWidgets('manual mileage update rejects negatives and saves '
        '(GAR-FR-06)', (tester) async {
      await start(tester);
      await tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      await tap(tester, find.byKey(const Key('vehicleDetails.updateOdometer')));

      await tester.enterText(find.byKey(const Key('odometer.field')), '-3');
      await tap(tester, find.byKey(const Key('odometer.save')));
      expect(find.text(he.vehicleOdometerNegative), findsOneWidget);
      expect(vehicles.odometerCalls, 0);

      await tester.enterText(find.byKey(const Key('odometer.field')), '61000');
      await tap(tester, find.byKey(const Key('odometer.save')));
      expect(find.byKey(const Key('odometer.done')), findsOneWidget);
      expect(vehicles.byId('a')!.details.odometerKm, 61000);
    });

    testWidgets('AC-12: editing shows the new details and creates no '
        'second vehicle', (tester) async {
      await start(tester);
      await tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      await tap(tester, find.byKey(const Key('vehicleDetails.menu')));
      await tap(tester, find.byKey(const Key('vehicleMenu.edit')));
      expect(find.text(he.vehicleFormEditTitle), findsOneWidget);

      await fill(tester, 'model', 'Yaris');
      await tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(find.byType(VehicleDetailsScreen), findsOneWidget);
      expect(find.text('Toyota Yaris'), findsWidgets);
      expect(vehicles.all, hasLength(2));
      expect(vehicles.createCalls, 0);
    });

    testWidgets('an archived vehicle is read-only in SCR-05', (tester) async {
      await start(tester);
      await openList(tester);
      await tap(tester, find.byKey(const Key('garage.tabArchived')));
      await tap(tester, find.text('Kia Niro'));
      expect(
        find.byKey(const Key('vehicleDetails.archivedNotice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('vehicleDetails.updateOdometer')),
        findsNothing,
      );
    });
  });
}

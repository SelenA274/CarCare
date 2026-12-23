// Application-layer tests for F1 My Garage with in-memory fakes.
// Traceability: GAR-FR-03/04, GAR-FR-07, GAR-FR-08, GAR-FR-09, GAR-FR-11,
// GAR-NFR-05 (no duplicate on double tap), GAR-AC-06/07/08/10/12.
import 'dart:async';

import 'package:car_care/features/vehicles/application/garage_controller.dart';
import 'package:car_care/features/vehicles/application/vehicle_actions_controller.dart';
import 'package:car_care/features/vehicles/application/vehicle_form_controller.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_files.dart';
import '../../helpers/fake_vehicle_repository.dart';

const _details = VehicleDetails(
  make: 'Mazda',
  model: '3',
  year: 2019,
  vehicleType: VehicleType.plugInHybrid,
  powertrain: Powertrain.electricPetrol,
);

void main() {
  late FakeVehicleRepository repository;
  late FakeFileStore files;
  late FakeAttachmentPicker picker;

  setUp(() {
    repository = FakeVehicleRepository();
    files = FakeFileStore();
    picker = FakeAttachmentPicker();
  });

  tearDown(() => repository.dispose());

  VehicleFormController form({Vehicle? existing, bool withFiles = true}) {
    final c = VehicleFormController(
      repository: repository,
      fileStore: withFiles ? files : null,
      picker: picker,
      ownerId: 'u1',
      existing: existing,
    );
    addTearDown(c.dispose);
    return c;
  }

  group('VehicleFormController', () {
    test('saves a new active vehicle for the owner (GAR-AC-02)', () async {
      final c = form();
      expect(await c.save(_details), isTrue);
      final saved = repository.byId(c.vehicleId)!;
      expect(saved.ownerId, 'u1');
      expect(saved.status, VehicleStatus.active);
      expect(saved.details, _details);
      expect(c.saveFailure, isNull);
    });

    test('a double tap creates one vehicle (GAR-NFR-05)', () async {
      final gate = Completer<void>();
      repository.gate = gate;
      final c = form();
      final first = c.save(_details);
      final second = c.save(_details);
      expect(c.isSaving, isTrue);
      gate.complete();
      expect(await first, isTrue);
      expect(await second, isFalse);
      expect(repository.createCalls, 1);
      expect(repository.all, hasLength(1));
    });

    test('a network failure is not a success; retry uses the same id '
        '(GAR-AC-10)', () async {
      repository.createFailure = DataFailure.network;
      final c = form();
      expect(await c.save(_details), isFalse);
      expect(c.saveFailure, DataFailure.network);
      expect(repository.all, isEmpty);

      repository.createFailure = null;
      expect(await c.save(_details), isTrue);
      expect(repository.all.single.id, c.vehicleId);
      expect(c.saveFailure, isNull);
    });

    test('editing updates the same vehicle (GAR-AC-12)', () async {
      repository = FakeVehicleRepository(initial: [testVehicle(ownerId: 'u1')]);
      final c = form(existing: repository.byId('v1'));
      expect(c.vehicleId, 'v1');
      expect(await c.save(_details), isTrue);
      expect(repository.all, hasLength(1));
      expect(repository.byId('v1')!.details, _details);
      expect(repository.updateCalls, 1);
      expect(repository.createCalls, 0);
    });

    test('an archived vehicle cannot be edited', () async {
      repository = FakeVehicleRepository(
        initial: [testVehicle(status: VehicleStatus.archived)],
      );
      final c = form(existing: repository.byId('v1'));
      expect(await c.save(_details), isFalse);
      expect(c.saveFailure, DataFailure.notAllowedInCurrentState);
    });

    test('uploads the picked image first, then saves its path', () async {
      picker.result = testPngAttachment();
      final c = form();
      await c.pickImage(ImageSourceOption.gallery);
      expect(c.pickedImage, isNotNull);

      expect(await c.save(_details), isTrue);
      final path = repository.byId(c.vehicleId)!.imagePath!;
      expect(path, startsWith('users/u1/vehicles/${c.vehicleId}/image/'));
      expect(path, endsWith('.png'));
      expect(files.files.keys, [path]);
    });

    test('an upload failure saves nothing, keeps the image and can be '
        'retried (GAR-AC-06)', () async {
      picker.result = testPngAttachment();
      files.uploadFailure = DataFailure.network;
      final c = form();
      await c.pickImage(ImageSourceOption.camera);

      expect(await c.save(_details), isFalse);
      expect(c.imageUploadFailed, isTrue);
      expect(c.saveFailure, DataFailure.network);
      expect(c.pickedImage, isNotNull);
      expect(repository.all, isEmpty);

      files.uploadFailure = null;
      expect(await c.save(_details), isTrue);
      expect(repository.all, hasLength(1));
    });

    test('a full storage quota saves nothing; the vehicle can be saved '
        'without the photo', () async {
      picker.result = testPngAttachment();
      files.uploadFailure = DataFailure.storageQuotaExceeded;
      final c = form();
      await c.pickImage(ImageSourceOption.gallery);

      expect(await c.save(_details), isFalse);
      expect(c.saveFailure, DataFailure.storageQuotaExceeded);
      expect(c.imageUploadFailed, isTrue);
      expect(repository.all, isEmpty);
      expect(files.files, isEmpty);

      c.removePickedImage();
      expect(await c.save(_details), isTrue);
      expect(repository.byId(c.vehicleId)!.imagePath, isNull);
    });

    test(
      'after the upload succeeded, a retry reuses the uploaded file',
      () async {
        picker.result = testPngAttachment();
        repository.createFailure = DataFailure.network;
        final c = form();
        await c.pickImage(ImageSourceOption.gallery);
        expect(await c.save(_details), isFalse);
        expect(c.imageUploadFailed, isFalse);

        repository.createFailure = null;
        expect(await c.save(_details), isTrue);
        expect(files.uploadCalls, 1);
        expect(files.files, hasLength(1));
      },
    );

    test('the user can continue without an image (GAR §9.3)', () async {
      picker.result = testPngAttachment();
      files.uploadFailure = DataFailure.permissionDenied;
      final c = form();
      await c.pickImage(ImageSourceOption.gallery);
      expect(await c.save(_details), isFalse);

      c.removePickedImage();
      expect(await c.save(_details), isTrue);
      expect(repository.byId(c.vehicleId)!.imagePath, isNull);
    });

    test('camera denied is reported; the gallery still works '
        '(GAR-FR-07)', () async {
      picker.failure = DataFailure.cameraUnavailable;
      final c = form();
      await c.pickImage(ImageSourceOption.camera);
      expect(c.imageFailure, DataFailure.cameraUnavailable);
      expect(c.pickedImage, isNull);

      picker
        ..failure = null
        ..result = testPngAttachment();
      await c.pickImage(ImageSourceOption.gallery);
      expect(c.imageFailure, isNull);
      expect(c.pickedImage, isNotNull);
    });

    test('cancelling the picker changes nothing', () async {
      picker.result = null;
      final c = form();
      await c.pickImage(ImageSourceOption.gallery);
      expect(c.pickedImage, isNull);
      expect(c.imageFailure, isNull);
    });

    test('replacing an image removes the previous file after saving', () async {
      const oldPath = 'users/u1/vehicles/v1/image/old.jpg';
      files.files[oldPath] = testPngBytes;
      repository = FakeVehicleRepository(
        initial: [testVehicle(ownerId: 'u1', imagePath: oldPath)],
      );
      picker.result = testPngAttachment();
      final c = form(existing: repository.byId('v1'));
      await c.pickImage(ImageSourceOption.gallery);
      expect(await c.save(_details), isTrue);
      await Future<void>.delayed(Duration.zero);

      final newPath = repository.byId('v1')!.imagePath!;
      expect(newPath, isNot(oldPath));
      expect(files.deletedFiles, [oldPath]);
      expect(files.files.keys, [newPath]);
    });

    test('without file storage, images are not offered', () async {
      picker.result = testPngAttachment();
      final c = form(withFiles: false);
      expect(c.canAddImage, isFalse);
      await c.pickImage(ImageSourceOption.gallery);
      expect(picker.requests, isEmpty);
      expect(await c.save(_details), isTrue);
    });
  });

  group('GarageController', () {
    GarageController garage() {
      final c = GarageController(repository: repository, ownerId: 'u1')
        ..start();
      addTearDown(c.dispose);
      return c;
    }

    test('splits active and archived vehicles; hides deleted ones', () async {
      repository = FakeVehicleRepository(
        initial: [
          testVehicle(id: 'a', createdAt: DateTime(2025, 1, 1)),
          testVehicle(
            id: 'b',
            status: VehicleStatus.archived,
            createdAt: DateTime(2025, 1, 2),
          ),
          testVehicle(id: 'c', createdAt: DateTime(2025, 1, 3)),
          testVehicle(id: 'other', ownerId: 'u2'),
        ],
      );
      final c = garage();
      expect(c.isLoading, isTrue);
      await pumpEventQueue();

      expect(c.isLoading, isFalse);
      expect(c.activeVehicles.map((v) => v.id), ['a', 'c']);
      expect(c.archivedVehicles.map((v) => v.id), ['b']);
      expect(c.vehicleById('other'), isNull);
    });

    test('selects the first active vehicle, keeps the user choice, and '
        'falls back when the choice is archived (GAR-FR-04)', () async {
      repository = FakeVehicleRepository(
        initial: [
          testVehicle(id: 'a', createdAt: DateTime(2025, 1, 1)),
          testVehicle(id: 'b', createdAt: DateTime(2025, 1, 2)),
        ],
      );
      final c = garage();
      await pumpEventQueue();
      expect(c.selectedVehicle!.id, 'a');

      c.select('b');
      expect(c.selectedVehicle!.id, 'b');

      await repository.archiveVehicle(ownerId: 'u1', vehicleId: 'b');
      await pumpEventQueue();
      expect(c.selectedVehicle!.id, 'a');
    });

    test('no active vehicle means no selection (empty state)', () async {
      repository = FakeVehicleRepository(
        initial: [testVehicle(status: VehicleStatus.archived)],
      );
      final c = garage();
      await pumpEventQueue();
      expect(c.selectedVehicle, isNull);
      expect(c.archivedVehicles, hasLength(1));
    });

    test('a loading failure is reported and can be retried', () async {
      repository.watchFailure = DataFailure.permissionDenied;
      final c = garage();
      await pumpEventQueue();
      expect(c.failure, DataFailure.permissionDenied);

      repository.watchFailure = null;
      c.retry();
      await pumpEventQueue();
      expect(c.failure, isNull);
      expect(c.hasLoaded, isTrue);
    });

    test('an interrupted deletion is completed in the background '
        '(GAR-FR-09)', () async {
      repository = FakeVehicleRepository(
        initial: [testVehicle(id: 'x', status: VehicleStatus.deleted)],
      );
      final c = garage();
      await pumpEventQueue();
      expect(c.vehicleById('x'), isNull);
      expect(repository.deleteCalls, 1);
      expect(repository.all, isEmpty);
    });
  });

  test('GarageController does not compete with a deletion that starts '
      'while it is listening', () async {
    repository = FakeVehicleRepository(initial: [testVehicle(id: 'x')]);
    repository.deleteFailure = DataFailure.network;
    final c = GarageController(repository: repository, ownerId: 'u1')..start();
    addTearDown(c.dispose);
    await pumpEventQueue();

    // A deletion run by a screen marks the vehicle, then fails.
    await expectLater(
      repository.deleteVehicle(ownerId: 'u1', vehicleId: 'x'),
      throwsA(isA<DataException>()),
    );
    await pumpEventQueue();
    expect(repository.deleteCalls, 1, reason: 'no background duplicate');
    expect(c.vehicleById('x'), isNull);
  });

  group('VehicleActionsController', () {
    VehicleActionsController actions() {
      final c = VehicleActionsController(repository: repository, ownerId: 'u1');
      addTearDown(c.dispose);
      return c;
    }

    test('archive keeps the vehicle as archived (GAR-AC-07)', () async {
      repository = FakeVehicleRepository(initial: [testVehicle()]);
      expect(await actions().archive('v1'), isTrue);
      expect(repository.byId('v1')!.status, VehicleStatus.archived);
    });

    test('a failed delete is reported and can be retried; success only '
        'when complete (GAR-AC-08)', () async {
      repository = FakeVehicleRepository(initial: [testVehicle()]);
      repository.deleteFailure = DataFailure.network;
      final c = actions();

      expect(await c.delete('v1'), isFalse);
      expect(c.failure, DataFailure.network);
      // Hidden, not gone.
      expect(repository.byId('v1')!.status, VehicleStatus.deleted);

      repository.deleteFailure = null;
      expect(await c.delete('v1'), isTrue);
      expect(repository.byId('v1'), isNull);
    });

    test('odometer update stores the new value', () async {
      repository = FakeVehicleRepository(initial: [testVehicle()]);
      expect(await actions().updateOdometer('v1', 60000), isTrue);
      expect(repository.byId('v1')!.details.odometerKm, 60000);
    });

    test('ignores a second action while one runs', () async {
      repository = FakeVehicleRepository(initial: [testVehicle()]);
      final gate = Completer<void>();
      repository.gate = gate;
      final c = actions();
      final first = c.archive('v1');
      expect(c.running, VehicleAction.archive);
      expect(await c.delete('v1'), isFalse);
      gate.complete();
      expect(await first, isTrue);
      expect(repository.deleteCalls, 0);
    });
  });

  group('VehicleFormController: unsaved uploads are cleaned up', () {
    // Disposed by the tests themselves (dispose starts the clean-up).
    VehicleFormController ownForm() => VehicleFormController(
      repository: repository,
      fileStore: files,
      picker: picker,
      ownerId: 'u1',
    );

    Future<String> uploadWithFailedSave(VehicleFormController c) async {
      picker.result = testPngAttachment();
      await c.pickImage(ImageSourceOption.gallery);
      repository.createFailure = DataFailure.network;
      expect(await c.save(_details), isFalse);
      expect(files.files, hasLength(1));
      return files.files.keys.single;
    }

    test('leaving a new-vehicle form after a failed save deletes the '
        'uploaded photo', () async {
      final c = ownForm();
      final path = await uploadWithFailedSave(c);
      c.dispose();
      await c.pendingCleanup;
      expect(files.deletedFiles, [path]);
      expect(files.files, isEmpty);
      expect(repository.all, isEmpty);
    });

    test('picking another photo deletes the previous unsaved upload; the '
        'saved one is kept', () async {
      final c = ownForm();
      final first = await uploadWithFailedSave(c);
      await c.pickImage(ImageSourceOption.gallery);
      await c.pendingCleanup;
      expect(files.deletedFiles, [first]);

      repository.createFailure = null;
      expect(await c.save(_details), isTrue);
      final saved = repository.byId(c.vehicleId)!.imagePath!;
      expect(saved, isNot(first));
      c.dispose();
      await c.pendingCleanup;
      expect(files.files.keys, [saved]);
      expect(files.deletedFiles, [first]);
    });

    test('removing the photo after a failed save deletes the upload', () async {
      final c = ownForm();
      final path = await uploadWithFailedSave(c);
      c.removePickedImage();
      await c.pendingCleanup;
      expect(files.deletedFiles, [path]);
      c.dispose();
    });

    test('a successful save keeps the photo when the form closes', () async {
      final c = ownForm();
      picker.result = testPngAttachment();
      await c.pickImage(ImageSourceOption.gallery);
      expect(await c.save(_details), isTrue);
      c.dispose();
      await c.pendingCleanup;
      expect(files.deletedFiles, isEmpty);
      expect(files.files, hasLength(1));
    });

    test('a save reported as failed that still reached the server keeps the '
        'photo the vehicle points to', () async {
      final c = ownForm();
      picker.result = testPngAttachment();
      await c.pickImage(ImageSourceOption.gallery);
      repository.createFailureAfterWrite = DataFailure.network;
      expect(await c.save(_details), isFalse);
      final path = files.files.keys.single;
      expect(repository.byId(c.vehicleId)!.imagePath, path);
      c.dispose();
      await c.pendingCleanup;
      expect(files.deletedFiles, isEmpty);
      expect(files.files.keys, [path]);
    });

    test('when the server cannot confirm, the upload is kept', () async {
      final c = ownForm();
      final path = await uploadWithFailedSave(c);
      repository.fetchFailure = DataFailure.network;
      c.dispose();
      await c.pendingCleanup;
      expect(files.deletedFiles, isEmpty);
      expect(files.files.keys, [path]);
    });
  });
}

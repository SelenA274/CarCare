// Pure domain and mapping tests for F1 My Garage.
// Traceability: GAR-FR-01, GAR-FR-02 / AC-03, GAR-FR-06 / AC-05, GAR §9.1.
import 'package:car_care/features/vehicles/data/vehicle_firestore_mapper.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/features/vehicles/domain/vehicle_storage_paths.dart';
import 'package:car_care/features/vehicles/domain/vehicle_validators.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VehicleValidators', () {
    test('make, model and year are required (GAR-FR-02)', () {
      expect(VehicleValidators.make(''), VehicleFieldError.makeRequired);
      expect(VehicleValidators.make('   '), VehicleFieldError.makeRequired);
      expect(VehicleValidators.make('Kia'), isNull);
      expect(VehicleValidators.model(null), VehicleFieldError.modelRequired);
      expect(VehicleValidators.model('Picanto'), isNull);
      expect(VehicleValidators.year(''), VehicleFieldError.yearRequired);
    });

    test('year must be a four-digit number', () {
      expect(VehicleValidators.year('2020'), isNull);
      expect(VehicleValidators.year(' 1999 '), isNull);
      for (final bad in ['20', '20201', '0999', 'abcd', '-200']) {
        expect(
          VehicleValidators.year(bad),
          VehicleFieldError.yearInvalid,
          reason: bad,
        );
      }
    });

    // BUG-QA-01 (QA 15/12/2026): year 3000 was accepted and stored.
    test('year is from 1900 to next year', () {
      final today = DateTime(2026, 12, 15);
      for (final ok in ['1900', '2026', '2027']) {
        expect(VehicleValidators.year(ok, today: today), isNull, reason: ok);
      }
      for (final bad in ['1899', '1000', '2028', '3000', '9999']) {
        expect(
          VehicleValidators.year(bad, today: today),
          VehicleFieldError.yearInvalid,
          reason: bad,
        );
      }
    });

    test('odometer is optional, whole and never negative (GAR-AC-05)', () {
      expect(VehicleValidators.odometer(''), isNull);
      expect(VehicleValidators.odometer('0'), isNull);
      expect(VehicleValidators.odometer('125000'), isNull);
      expect(
        VehicleValidators.odometer('-1'),
        VehicleFieldError.odometerNegative,
      );
      expect(
        VehicleValidators.odometer('-500'),
        VehicleFieldError.odometerNegative,
      );
      expect(
        VehicleValidators.odometer('1.5'),
        VehicleFieldError.odometerInvalid,
      );
      expect(
        VehicleValidators.odometer('12a'),
        VehicleFieldError.odometerInvalid,
      );
      expect(
        VehicleValidators.odometer('-'),
        VehicleFieldError.odometerInvalid,
      );
    });

    test('buildDetails trims text and turns empty optionals into null', () {
      final details = VehicleValidators.buildDetails(
        make: ' Toyota ',
        model: ' Corolla',
        year: '2020',
        licensePlate: '   ',
        odometer: '',
        insuranceExpiry: DateTime(2027, 3, 4, 15, 30),
      );
      expect(details.make, 'Toyota');
      expect(details.model, 'Corolla');
      expect(details.year, 2020);
      expect(details.licensePlate, isNull);
      expect(details.odometerKm, isNull);
      expect(details.fuelType, isNull);
      // Calendar date only.
      expect(details.insuranceExpiry, DateTime(2027, 3, 4));
      expect(details.licenseExpiry, isNull);
    });
  });

  group('VehicleFirestoreMapper', () {
    test('writes every field, optional ones as null', () {
      final map = VehicleFirestoreMapper.detailsToMap(
        const VehicleDetails(make: 'Kia', model: 'Niro', year: 2022),
        imagePath: null,
      );
      expect(map, {
        'make': 'Kia',
        'model': 'Niro',
        'year': 2022,
        'licensePlate': null,
        'odometerKm': null,
        'fuelType': null,
        'insuranceExpiry': null,
        'licenseExpiry': null,
        'imagePath': null,
      });
    });

    test('round-trips a full vehicle; dates are YYYY-MM-DD strings', () {
      final details = VehicleDetails(
        make: 'Kia',
        model: 'Niro',
        year: 2022,
        licensePlate: '123-45-678',
        odometerKm: 1500,
        fuelType: FuelType.hybrid,
        insuranceExpiry: DateTime(2027, 1, 5),
        licenseExpiry: DateTime(2026, 12, 31),
      );
      final map = VehicleFirestoreMapper.detailsToMap(
        details,
        imagePath: 'users/u1/vehicles/v1/image/a.jpg',
      );
      expect(map['insuranceExpiry'], '2027-01-05');
      expect(map['licenseExpiry'], '2026-12-31');
      expect(map['fuelType'], 'hybrid');

      final created = Timestamp.fromDate(DateTime(2026, 1, 1));
      final vehicle = VehicleFirestoreMapper.fromDocument('v1', {
        ...map,
        'ownerId': 'u1',
        'status': 'archived',
        'createdAt': created,
        'updatedAt': created,
      });
      expect(vehicle.id, 'v1');
      expect(vehicle.ownerId, 'u1');
      expect(vehicle.details, details);
      expect(vehicle.status, VehicleStatus.archived);
      expect(vehicle.imagePath, 'users/u1/vehicles/v1/image/a.jpg');
      expect(vehicle.createdAt, DateTime(2026, 1, 1));
    });

    test('an unknown status is treated as archived (read-only)', () {
      expect(
        VehicleFirestoreMapper.statusFromName('something'),
        VehicleStatus.archived,
      );
      expect(
        VehicleFirestoreMapper.statusFromName(null),
        VehicleStatus.archived,
      );
      expect(
        VehicleFirestoreMapper.statusFromName('deleted'),
        VehicleStatus.deleted,
      );
    });
  });

  test('image paths are unique, inside the vehicle folder and match the '
      'Firestore rule pattern', () {
    final a = VehicleStoragePaths.newImagePath('u1', 'v1', AttachmentType.jpeg);
    final b = VehicleStoragePaths.newImagePath('u1', 'v1', AttachmentType.png);
    expect(a, isNot(b));
    final rule = RegExp(
      r'^users/u1/vehicles/v1/image/[A-Za-z0-9]{20}[.](jpg|png)$',
    );
    expect(rule.hasMatch(a), isTrue, reason: a);
    expect(rule.hasMatch(b), isTrue, reason: b);
    expect(a, startsWith('${VehicleStoragePaths.vehicleFolder('u1', 'v1')}/'));
  });
}

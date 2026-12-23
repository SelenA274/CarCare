// Pure domain and mapping tests for F1 My Garage.
// Traceability: GAR-FR-01, GAR-FR-02 / AC-03, GAR-FR-06 / AC-05,
// GAR-FR-13 / AC-14, GAR §9.1.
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

    test('the vehicle type is required (GAR-AC-03)', () {
      expect(
        VehicleValidators.vehicleType(null),
        VehicleFieldError.vehicleTypeRequired,
      );
      for (final type in VehicleType.values) {
        expect(VehicleValidators.vehicleType(type), isNull);
      }
    });

    test('a powertrain is required for both hybrid types only '
        '(GAR-AC-14)', () {
      for (final type in VehicleType.values) {
        final hybrid =
            type == VehicleType.hybrid || type == VehicleType.plugInHybrid;
        expect(
          VehicleValidators.powertrain(type, null),
          hybrid ? VehicleFieldError.powertrainRequired : isNull,
          reason: type.name,
        );
        expect(
          VehicleValidators.powertrain(type, Powertrain.electricDiesel),
          isNull,
        );
      }
      expect(VehicleValidators.powertrain(null, null), isNull);
    });

    test('battery capacity is optional and more than 0, up to 1,000 kWh', () {
      for (final ok in ['', '  ', '60', '77.4', '77,45', '0.01', '1000']) {
        expect(VehicleValidators.batteryCapacity(ok), isNull, reason: ok);
      }
      for (final (bad, error) in const [
        ('0', VehicleFieldError.batteryCapacityNotPositive),
        ('-5', VehicleFieldError.batteryCapacityNotPositive),
        ('abc', VehicleFieldError.batteryCapacityInvalid),
        ('1.2.3', VehicleFieldError.batteryCapacityInvalid),
        ('60.123', VehicleFieldError.batteryCapacityInvalid),
        ('1000.01', VehicleFieldError.batteryCapacityTooLarge),
      ]) {
        expect(VehicleValidators.batteryCapacity(bad), error, reason: bad);
      }
      expect(VehicleValidators.batteryInputText(77.4), '77.4');
      expect(VehicleValidators.batteryInputText(60), '60');
    });

    test('buildDetails keeps only the values that apply to the type', () {
      VehicleDetails build(VehicleType type) => VehicleValidators.buildDetails(
        make: 'Kia',
        model: 'Niro',
        year: '2022',
        licensePlate: '',
        odometer: '',
        vehicleType: type,
        powertrain: Powertrain.electricDiesel,
        batteryCapacity: '64,8',
      );
      for (final type in VehicleType.values) {
        final details = build(type);
        expect(details.vehicleType, type);
        expect(
          details.powertrain,
          type.needsPowertrain ? Powertrain.electricDiesel : isNull,
          reason: type.name,
        );
        expect(
          details.batteryCapacityKwh,
          type == VehicleType.electric ? 64.8 : isNull,
          reason: type.name,
        );
      }
    });

    test('the type decides refuelling and fuel consumption '
        '(GAR-AC-13, FR-017, FR-018)', () {
      expect(VehicleType.values.where((t) => t.canRefuel), [
        VehicleType.petrol,
        VehicleType.diesel,
        VehicleType.hybrid,
        VehicleType.plugInHybrid,
      ]);
      expect(VehicleType.values.where((t) => t.showsFuelConsumption), [
        VehicleType.petrol,
        VehicleType.diesel,
        VehicleType.hybrid,
      ]);
    });

    test('buildDetails trims text and turns empty optionals into null', () {
      final details = VehicleValidators.buildDetails(
        make: ' Toyota ',
        model: ' Corolla',
        year: '2020',
        licensePlate: '   ',
        odometer: '',
        vehicleType: VehicleType.electric,
        batteryCapacity: ' ',
        insuranceExpiry: DateTime(2027, 3, 4, 15, 30),
      );
      expect(details.make, 'Toyota');
      expect(details.model, 'Corolla');
      expect(details.year, 2020);
      expect(details.licensePlate, isNull);
      expect(details.odometerKm, isNull);
      expect(details.vehicleType, VehicleType.electric);
      expect(details.powertrain, isNull);
      expect(details.batteryCapacityKwh, isNull);
      // Calendar date only.
      expect(details.insuranceExpiry, DateTime(2027, 3, 4));
      expect(details.licenseExpiry, isNull);
    });
  });

  group('VehicleFirestoreMapper', () {
    test('writes every field, optional ones as null', () {
      final map = VehicleFirestoreMapper.detailsToMap(
        const VehicleDetails(
          make: 'Kia',
          model: 'Niro',
          year: 2022,
          vehicleType: VehicleType.petrol,
        ),
        imagePath: null,
      );
      expect(map, {
        'make': 'Kia',
        'model': 'Niro',
        'year': 2022,
        'licensePlate': null,
        'odometerKm': null,
        'fuelType': 'petrol',
        'powertrain': null,
        'batteryCapacityKwh': null,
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
        vehicleType: VehicleType.plugInHybrid,
        powertrain: Powertrain.electricDiesel,
        insuranceExpiry: DateTime(2027, 1, 5),
        licenseExpiry: DateTime(2026, 12, 31),
      );
      final map = VehicleFirestoreMapper.detailsToMap(
        details,
        imagePath: 'users/u1/vehicles/v1/image/a.jpg',
      );
      expect(map['insuranceExpiry'], '2027-01-05');
      expect(map['licenseExpiry'], '2026-12-31');
      expect(map['fuelType'], 'plugInHybrid');
      expect(map['powertrain'], 'electricDiesel');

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

    test('reads a battery capacity stored as a whole or decimal number', () {
      for (final (stored, expected) in const [(60, 60.0), (77.4, 77.4)]) {
        final vehicle = VehicleFirestoreMapper.fromDocument('v1', {
          'make': 'Kia',
          'model': 'EV6',
          'year': 2024,
          'fuelType': 'electric',
          'batteryCapacityKwh': stored,
          'status': 'active',
        });
        expect(vehicle.details.vehicleType, VehicleType.electric);
        expect(vehicle.details.batteryCapacityKwh, expected);
      }
    });

    test('a vehicle without a valid type is an error, never a guess', () {
      for (final type in [null, 'lpg']) {
        expect(
          () => VehicleFirestoreMapper.fromDocument('v1', {
            'make': 'Kia',
            'model': 'Niro',
            'year': 2022,
            'fuelType': type,
            'status': 'active',
          }),
          throwsFormatException,
        );
      }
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

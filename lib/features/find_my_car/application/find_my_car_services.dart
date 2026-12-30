import '../domain/parking_notification.dart';
import '../domain/parking_repository.dart';

/// The services of Find My Car. Created once in `main.dart` and replaced by
/// fakes in tests. The device location and the link opener are shared with
/// Garage Finder (`GarageServices.garageFinder`).
class FindMyCarServices {
  const FindMyCarServices({required this.repository, required this.markers});

  /// The account's parking spot (`users/{uid}/parking/current`).
  final ParkingRepository repository;

  /// Which reminder belongs to this device, per account (D8).
  final ParkingReminderMarkers markers;
}

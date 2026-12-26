import 'package:geolocator/geolocator.dart';

import '../data/cities.dart';

enum LocationError { serviceOff, denied, failed }

class LocationResult {
  final City? city;
  final LocationError? error;
  const LocationResult.ok(City this.city) : error = null;
  const LocationResult.fail(LocationError this.error) : city = null;
}

/// Gets a coarse GPS fix and turns it into a "My location" city for prayer
/// times. Coarse accuracy is plenty for prayer times and kinder to privacy.
class LocationService {
  /// Whether the OS permission is already granted, without asking. Lets the
  /// UI explain the value first (priming) only when a prompt would appear.
  static Future<bool> hasPermission() async {
    try {
      final perm = await Geolocator.checkPermission().timeout(const Duration(seconds: 2), onTimeout: () => LocationPermission.denied);
      return perm == LocationPermission.always || perm == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static Future<LocationResult> currentCity() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.fail(LocationError.serviceOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return const LocationResult.fail(LocationError.denied);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
      );
      return LocationResult.ok(City.custom(pos.latitude, pos.longitude));
    } catch (_) {
      return const LocationResult.fail(LocationError.failed);
    }
  }
}

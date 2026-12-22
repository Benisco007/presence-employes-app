// Position GPS et précision (geolocator), vérification du périmètre.
// Marie-Josée — issue #11.
import 'package:geolocator/geolocator.dart';

import '../../features/attendance/domain/attendance.dart';

class GpsPosition {
  const GpsPosition({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.isMockLocation,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final bool isMockLocation;
}

enum LocationError { serviceDisabled, permissionDenied, unavailable }

sealed class LocationResult {
  const LocationResult();
}

class LocationOk extends LocationResult {
  const LocationOk(this.position);
  final GpsPosition position;
}

class LocationFailed extends LocationResult {
  const LocationFailed(this.error);
  final LocationError error;
}

abstract class LocationProvider {
  Future<LocationResult> currentPosition();
}

class LocationService implements LocationProvider {
  @override
  Future<LocationResult> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationFailed(LocationError.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationFailed(LocationError.permissionDenied);
      }
      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 30),
          ),
        );
      } catch (_) {
        // Repli : dernière position connue du téléphone (souvent
        // disponible même quand le GPS met du temps à accrocher).
        final last = await Geolocator.getLastKnownPosition();
        if (last == null) rethrow;
        pos = last;
      }
      return LocationOk(
        GpsPosition(
          latitude: pos.latitude,
          longitude: pos.longitude,
          accuracyMeters: pos.accuracy,
          isMockLocation: pos.isMocked,
        ),
      );
    } catch (_) {
      return const LocationFailed(LocationError.unavailable);
    }
  }

  /// Distance en mètres entre deux points (périmètre autorisé).
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      haversineMeters(lat1, lng1, lat2, lng2);
}

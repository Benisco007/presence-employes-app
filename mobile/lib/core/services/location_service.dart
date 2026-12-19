// Position GPS et précision (geolocator), vérification du périmètre.
// Responsable : Marie-Josée — issue #11.
import 'package:geolocator/geolocator.dart';

class LocationService {
  /// Position actuelle, ou null si le service/permission est indisponible.
  Future<Position?> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return Geolocator.getCurrentPosition();
  }

  /// Distance en mètres entre deux points (pour le périmètre autorisé).
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
}

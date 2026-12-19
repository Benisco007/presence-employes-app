// Authentification par empreinte digitale (local_auth).
// L'application ne reçoit que le succès ou l'échec : aucune donnée
// biométrique n'est transmise ni stockée.
// Responsable : Marie-Josée — issue #11.
import 'package:local_auth/local_auth.dart';

class BiometricService {
  BiometricService([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// true si l'empreinte est validée localement par Android.
  Future<bool> authenticate() async {
    final canCheck = await _auth.canCheckBiometrics;
    if (!canCheck) return false;
    return _auth.authenticate(
      localizedReason: 'Confirmez votre présence avec votre empreinte',
      biometricOnly: true,
    );
  }
}

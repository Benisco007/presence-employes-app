// Authentification par empreinte digitale (local_auth) — Marie-Josée, #11.
// L'application ne reçoit que le succès ou l'échec : aucune donnée
// biométrique n'est transmise ni stockée.
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricResult { success, notRecognized, unavailable }

abstract class BiometricAuthenticator {
  Future<BiometricResult> authenticate();
}

class BiometricService implements BiometricAuthenticator {
  BiometricService([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<BiometricResult> authenticate() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) return BiometricResult.unavailable;
      final ok = await _auth.authenticate(
        localizedReason: 'Confirmez votre présence avec votre empreinte',
        biometricOnly: true,
      );
      return ok ? BiometricResult.success : BiometricResult.notRecognized;
    } on PlatformException {
      return BiometricResult.unavailable;
    }
  }
}

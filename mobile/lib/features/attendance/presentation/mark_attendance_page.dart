import 'package:flutter/material.dart';

import '../../../core/services/biometric_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/storage/local_database.dart';
import '../data/attendance_repository.dart';
import '../domain/attendance.dart';
import 'status_badge.dart';

/// Écran de marquage en 2 étapes : 1. Position GPS, 2. Empreinte (issue #11).
/// Hors ligne : la présence part dans la file locale (issue #12).
class MarkAttendancePage extends StatefulWidget {
  const MarkAttendancePage({
    super.key,
    required this.settings,
    required this.repository,
    required this.database,
    this.locationProvider,
    this.biometric,
    this.connectivity,
    this.now,
  });

  final CompanySettings settings;
  final AttendanceRepository repository;
  final LocalAttendanceStore database;
  final LocationProvider? locationProvider;
  final BiometricAuthenticator? biometric;
  final ConnectivityChecker? connectivity;
  final DateTime Function()? now;

  @override
  State<MarkAttendancePage> createState() => _MarkAttendancePageState();
}

enum _Phase { locating, gpsError, readyForFingerprint, verifying, done, failed }

class _MarkAttendancePageState extends State<MarkAttendancePage> {
  _Phase _phase = _Phase.locating;
  GpsPosition? _position;
  double? _distance;
  String? _errorTitle;
  String? _errorBody;
  AttendanceRecord? _confirmed;
  bool _pendingSync = false;
  DateTime? _capturedAt;

  LocationProvider get _location =>
      widget.locationProvider ?? LocationService();
  BiometricAuthenticator get _biometric =>
      widget.biometric ?? BiometricService();
  ConnectivityChecker get _connectivity =>
      widget.connectivity ?? ConnectivityService();

  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    setState(() {
      _phase = _Phase.locating;
      _errorTitle = null;
    });
    final result = await _location.currentPosition();
    if (!mounted) return;
    switch (result) {
      case LocationFailed(:final error):
        setState(() {
          _phase = _Phase.gpsError;
          _errorTitle = 'GPS indisponible';
          _errorBody = switch (error) {
            LocationError.serviceDisabled =>
              'Activez la localisation à haute précision dans les réglages du téléphone.',
            LocationError.permissionDenied =>
              "Autorisez l'application à utiliser votre position.",
            LocationError.unavailable =>
              "L'application ne parvient pas à obtenir votre position. Placez-vous à l'extérieur ou près d'une fenêtre.",
          };
        });
      case LocationOk(:final position):
        final distance = haversineMeters(
          position.latitude,
          position.longitude,
          widget.settings.companyLatitude,
          widget.settings.companyLongitude,
        );
        setState(() {
          _position = position;
          _distance = distance;
        });
        if (position.accuracyMeters > 100) {
          setState(() {
            _phase = _Phase.gpsError;
            _errorTitle = 'Position GPS trop imprécise';
            _errorBody =
                'Précision actuelle : ${position.accuracyMeters.round()} m. '
                'Placez-vous à l\'extérieur ou près d\'une fenêtre, puis réessayez.';
          });
        } else if (distance > widget.settings.allowedRadiusMeters) {
          setState(() {
            _phase = _Phase.gpsError;
            _errorTitle = 'Hors du périmètre autorisé';
            _errorBody =
                'Vous êtes à ${distance.round()} m de l\'entreprise, '
                'périmètre autorisé : ${widget.settings.allowedRadiusMeters} m. '
                'Rapprochez-vous de l\'entrée, puis réessayez.';
          });
        } else {
          setState(() => _phase = _Phase.readyForFingerprint);
        }
    }
  }

  Future<void> _verifyFingerprint() async {
    setState(() => _phase = _Phase.verifying);
    final result = await _biometric.authenticate();
    if (!mounted) return;
    if (result != BiometricResult.success) {
      setState(() {
        _phase = _Phase.failed;
        _errorTitle = result == BiometricResult.unavailable
            ? 'Empreinte indisponible'
            : 'Empreinte non reconnue';
        _errorBody = result == BiometricResult.unavailable
            ? "Aucune empreinte n'est configurée sur ce téléphone. Configurez-la dans les réglages Android."
            : "Android n'a pas reconnu votre empreinte digitale. Essuyez le capteur et vos doigts, posez le doigt bien à plat, puis réessayez.";
      });
      return;
    }
    await _submit();
  }

  Future<void> _submit() async {
    final pos = _position!;
    final capturedAt = (widget.now ?? DateTime.now)();
    _capturedAt = capturedAt;
    final pending = PendingAttendance(
      clientUuid: generateClientUuid(),
      capturedAt: capturedAt,
      latitude: pos.latitude,
      longitude: pos.longitude,
      gpsAccuracy: pos.accuracyMeters,
      biometricVerified: true,
      isMockLocation: pos.isMockLocation,
    );

    final online = await _connectivity.isOnline;
    if (online) {
      final result = await widget.repository.submit(pending);
      if (!mounted) return;
      switch (result) {
        case SubmitSynced(:final record):
          setState(() {
            _confirmed = record;
            _pendingSync = false;
            _phase = _Phase.done;
          });
          return;
        case SubmitConflict(:final message):
          setState(() {
            _phase = _Phase.failed;
            _errorTitle = 'Présence déjà enregistrée';
            _errorBody = message;
          });
          return;
        case SubmitRejected(:final message):
          setState(() {
            _phase = _Phase.failed;
            _errorTitle = 'Présence non validée';
            _errorBody = message;
          });
          return;
        case SubmitOffline():
          break; // on bascule dans la file locale ci-dessous
      }
    }
    // Hors ligne (ou serveur injoignable) : file locale + synchro différée.
    await widget.database.enqueue(pending);
    if (!mounted) return;
    setState(() {
      _pendingSync = true;
      _phase = _Phase.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Marquer ma présence')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          _Phase.locating => _stepView(
            step: 1,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF14532D)),
                SizedBox(height: 16),
                Text('Recherche de votre position…'),
              ],
            ),
          ),
          _Phase.gpsError => _errorView(onRetry: _locate),
          _Phase.readyForFingerprint || _Phase.verifying => _fingerprintView(),
          _Phase.failed => _errorView(onRetry: _locate),
          _Phase.done => _confirmationView(),
        },
      ),
    );
  }

  Widget _stepView({required int step, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _stepChip(1, 'Position GPS', active: step == 1, done: step > 1),
            const SizedBox(width: 8),
            _stepChip(2, 'Empreinte digitale', active: step == 2, done: false),
          ],
        ),
        const SizedBox(height: 24),
        Expanded(child: Center(child: child)),
      ],
    );
  }

  Widget _stepChip(
    int n,
    String label, {
    required bool active,
    required bool done,
  }) {
    final color = (active || done)
        ? const Color(0xFF14532D)
        : const Color(0xFF8B928E);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE4F0E7) : Colors.white,
          border: Border.all(color: const Color(0xFFCFCDC4)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : Icons.circle_outlined,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '$n. $label',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fingerprintView() {
    final verifying = _phase == _Phase.verifying;
    return _stepView(
      step: 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.location_on, color: Color(0xFF14532D)),
                      SizedBox(width: 8),
                      Text(
                        'Position confirmée',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Distance de l'entreprise : ${_distance?.round()} m "
                    '(périmètre autorisé : ${widget.settings.allowedRadiusMeters} m)',
                  ),
                  Text(
                    'Précision du GPS : ${_position?.accuracyMeters.round()} m',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Icon(Icons.fingerprint, size: 96, color: Color(0xFF14532D)),
          const SizedBox(height: 12),
          const Text(
            'Appuyez sur le bouton, puis posez votre doigt sur le capteur.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: verifying ? null : _verifyFingerprint,
            icon: const Icon(Icons.fingerprint),
            label: Text(verifying ? 'Vérification…' : 'Vérifier mon empreinte'),
          ),
        ],
      ),
    );
  }

  Widget _errorView({required VoidCallback onRetry}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.error_outline, size: 72, color: Color(0xFFA3261D)),
        const SizedBox(height: 16),
        Text(
          _errorTitle ?? 'Présence non validée',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(_errorBody ?? '', textAlign: TextAlign.center),
        if (_distance != null) ...[
          const SizedBox(height: 8),
          Text(
            "Distance de l'entreprise : ${_distance!.round()} m",
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Retour'),
        ),
      ],
    );
  }

  Widget _confirmationView() {
    final captured = _confirmed?.capturedAt ?? _capturedAt ?? DateTime.now();
    final status = _pendingSync
        ? AttendanceStatus.pending
        : (_confirmed?.status ?? AttendanceStatus.present);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          _pendingSync ? Icons.cloud_off_outlined : Icons.check_circle,
          size: 88,
          color: _pendingSync
              ? const Color(0xFF8F4B00)
              : const Color(0xFF14532D),
        ),
        const SizedBox(height: 16),
        Text(
          _pendingSync
              ? 'Présence enregistrée sur le téléphone'
              : 'Présence enregistrée',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Heure d\'arrivée : ${formatHour(captured)}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Center(child: StatusBadge(status: status)),
        if (_pendingSync) ...[
          const SizedBox(height: 12),
          const Text(
            'En attente de synchronisation : elle sera envoyée automatiquement '
            'dès le retour de la connexion.',
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Terminé'),
        ),
      ],
    );
  }
}

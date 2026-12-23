import 'package:flutter/material.dart';

import '../../../core/services/biometric_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/storage/local_database.dart';
import '../data/attendance_repository.dart';
import '../domain/attendance.dart';
import 'mark_attendance_page.dart';
import 'status_badge.dart';

/// Accueil employé (issue #11) : état du jour, heure prévue, marquage.
/// À brancher dans la navigation de Mindy (voir rapport) : widget autonome,
/// dépendances injectables pour les tests.
class AttendanceHomePage extends StatefulWidget {
  const AttendanceHomePage({
    super.key,
    this.repository,
    this.database,
    this.locationProvider,
    this.biometric,
    this.connectivity,
    this.employeeName,
    this.now,
  });

  final AttendanceRepository? repository;
  final LocalAttendanceStore? database;
  final LocationProvider? locationProvider;
  final BiometricAuthenticator? biometric;
  final ConnectivityChecker? connectivity;
  final String? employeeName;
  final DateTime Function()? now;

  @override
  State<AttendanceHomePage> createState() => _AttendanceHomePageState();
}

class _AttendanceHomePageState extends State<AttendanceHomePage> {
  late final AttendanceRepository _repository =
      widget.repository ?? ApiAttendanceRepository();
  late final LocalAttendanceStore _database =
      widget.database ?? LocalDatabase();
  SyncService? _sync;

  bool _loading = true;
  String? _error;
  AttendanceRecord? _today;
  PendingAttendance? _pendingToday;
  CompanySettings? _settings;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _sync = SyncService(
      repository: _repository,
      database: _database,
      connectivity: widget.connectivity,
    )..start();
    _load();
  }

  @override
  void dispose() {
    _sync?.stop();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Synchronise d'abord ce qui attendait (retour de connexion),
      // sans jamais bloquer l'écran si la base locale ou le réseau
      // ne répond pas.
      await _sync?.syncPendingAttendances().timeout(
        const Duration(seconds: 8),
        onTimeout: () => SyncReport(),
      );
      final settings = await _repository.settings();
      await _database.cacheSettings(settings);
      final today = await _repository.today();
      final pending = await _database.pendingForDay(_now);
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _today = today;
        _pendingToday = today == null ? pending : null;
        _loading = false;
      });
    } catch (_) {
      // Hors ligne : on retombe sur les paramètres en cache et la file locale.
      final cached = await _database.cachedSettings().timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
      final pending = await _database
          .pendingForDay(_now)
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
      if (!mounted) return;
      setState(() {
        _settings = cached;
        _pendingToday = pending;
        _loading = false;
        _error = cached == null
            ? 'Connectez-vous une première fois en ligne pour récupérer '
                  'les paramètres de l\'entreprise.'
            : null;
      });
    }
  }

  // Paramètres de repli : la page et le bouton de marquage doivent
  // s'afficher immédiatement, même si le serveur ou la base locale
  // ne répond pas. Les vrais paramètres remplacent ceux-ci dès
  // qu'ils arrivent.
  static const _fallbackSettings = CompanySettings(
    expectedArrivalTime: '08:00',
    lateToleranceMinutes: 10,
    workingDays: [1, 2, 3, 4, 5],
    companyLatitude: 6.3703,
    companyLongitude: 2.3912,
    allowedRadiusMeters: 100,
  );

  Future<void> _mark() async {
    if (_loading || _today != null || _pendingToday != null) return;
    // Toujours relire les paramètres du serveur avant de marquer :
    // sinon on compare la position à d'anciennes coordonnées.
    final messenger = ScaffoldMessenger.of(context);
    CompanySettings settings;
    try {
      settings = await _repository.settings().timeout(
        const Duration(seconds: 10),
      );
      if (mounted) setState(() => _settings = settings);
    } catch (_) {
      final cached = await _database.cachedSettings().timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
      if (cached == null) {
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Paramètres de l\'entreprise indisponibles. '
                'Vérifiez la connexion au serveur puis réessayez.',
              ),
            ),
          );
        }
        return;
      }
      settings = cached;
    }
    if (!mounted) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MarkAttendancePage(
          settings: settings,
          repository: _repository,
          database: _database,
          locationProvider: widget.locationProvider,
          biometric: widget.biometric,
          connectivity: widget.connectivity,
          now: widget.now,
        ),
      ),
    );
    if (done == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Présence')),
      // Affichage immédiat, sans écran de chargement bloquant :
      // les données se mettent à jour en arrière-plan.
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.employeeName != null)
              Text(
                'Bonjour ${widget.employeeName}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            Text(
              formatFrenchDate(_now),
              style: const TextStyle(color: Color(0xFF5A5A52)),
            ),
            const SizedBox(height: 20),
            if (_loading) ...[
              const LinearProgressIndicator(
                color: Color(0xFF14532D),
                backgroundColor: Color(0xFFDCEBE4),
              ),
              const SizedBox(height: 16),
            ],
            if (_error != null) _errorCard(_error!),
            _todayCard(),
            const SizedBox(height: 20),
            _settingsCard(_settings ?? _fallbackSettings),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(String message) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_outlined, color: Color(0xFF8F4B00)),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  Widget _todayCard() {
    final today = _today;
    final pending = _pendingToday;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Aujourd'hui",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (today != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Arrivée à ${formatHour(today.capturedAt)}',
                    style: const TextStyle(fontSize: 18),
                  ),
                  StatusBadge(status: today.status),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Votre présence du jour est enregistrée.'),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: null,
                icon: Icon(Icons.check_circle_outline),
                label: Text('Présence déjà marquée'),
              ),
            ] else if (pending != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Arrivée à ${formatHour(pending.capturedAt)}',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const StatusBadge(status: AttendanceStatus.pending),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Présence enregistrée sur le téléphone — en attente de '
                'synchronisation. Elle partira automatiquement au retour '
                'de la connexion.',
              ),
            ] else ...[
              const Text(
                'Présence non marquée',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Marquez votre arrivée avec votre empreinte digitale, '
                'dans le périmètre de l\'entreprise.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loading ? null : _mark,
                icon: Icon(_loading ? Icons.hourglass_top : Icons.fingerprint),
                label: Text(
                  _loading
                      ? 'Vérification de la présence…'
                      : 'Marquer ma présence',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _settingsCard(CompanySettings s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Horaire de l\'entreprise',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Arrivée prévue à ${s.expectedArrivalTime} · '
              'tolérance de ${s.lateToleranceMinutes} minutes',
            ),
            Text(
              'Périmètre autorisé : ${s.allowedRadiusMeters} m '
              'autour de l\'entreprise',
            ),
          ],
        ),
      ),
    );
  }
}

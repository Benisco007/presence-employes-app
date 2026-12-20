// Synchronisation des présences en attente (file locale -> API) — #12.
// Envoi automatique au retour du réseau, idempotence par client_uuid :
// renvoyer le même client_uuid ne crée pas de doublon côté serveur.
import 'dart:async';

import '../../features/attendance/data/attendance_repository.dart';
import '../../features/attendance/domain/attendance.dart';
import '../storage/local_database.dart';
import 'connectivity_service.dart';

class SyncReport {
  const SyncReport({
    this.synced = 0,
    this.conflicts = 0,
    this.stillWaiting = 0,
  });
  final int synced;
  final int conflicts;
  final int stillWaiting;
}

class SyncService {
  SyncService({
    required AttendanceRepository repository,
    required LocalAttendanceStore database,
    ConnectivityChecker? connectivity,
  }) : _repository = repository,
       _database = database,
       _connectivity = connectivity ?? ConnectivityService();

  final AttendanceRepository _repository;
  final LocalAttendanceStore _database;
  final ConnectivityChecker _connectivity;
  StreamSubscription<bool>? _subscription;
  bool _running = false;

  /// Démarre l'écoute : synchronise dès que la connexion revient.
  void start() {
    _subscription ??= _connectivity.onStatusChanged.listen((online) {
      if (online) syncPendingAttendances();
    });
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  /// Envoie chaque présence en attente. Un conflit 409 est marqué localement
  /// (présence déjà enregistrée ce jour-là) et n'est plus réessayé.
  Future<SyncReport> syncPendingAttendances() async {
    if (_running) return const SyncReport();
    _running = true;
    var synced = 0, conflicts = 0, waiting = 0;
    try {
      final pending = await _database.pendingList();
      for (final item in pending) {
        if (item.state == PendingState.conflict) {
          conflicts++;
          continue;
        }
        final result = await _repository.submit(item);
        switch (result) {
          case SubmitSynced():
            await _database.removePending(item.clientUuid);
            synced++;
          case SubmitConflict():
            await _database.markConflict(item.clientUuid);
            conflicts++;
          case SubmitRejected():
            // Refus définitif du serveur (ex. hors périmètre revérifié) :
            // on marque en conflit pour ne pas boucler, visible dans l'app.
            await _database.markConflict(item.clientUuid);
            conflicts++;
          case SubmitOffline():
            waiting++;
        }
      }
    } finally {
      _running = false;
    }
    return SyncReport(
      synced: synced,
      conflicts: conflicts,
      stillWaiting: waiting,
    );
  }
}

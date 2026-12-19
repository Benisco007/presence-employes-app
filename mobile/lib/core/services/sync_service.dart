// Synchronisation des présences en attente (file locale -> API).
// À compléter avec local_database.dart : envoi automatique au retour
// du réseau, idempotence par client_uuid (voir docs/api.md).
// Responsable : Marie-Josée — issue #12.

class SyncService {
  // TODO(Marie-Josée, #12) : lire la file locale, POST /attendances,
  // marquer synchronisé après confirmation du serveur, réessayer en cas d'échec.
  Future<void> syncPendingAttendances() async {}
}

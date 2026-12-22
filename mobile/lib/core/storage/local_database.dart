import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/attendance/domain/attendance.dart';

/// Base locale SQLite (drift) des présences en attente de synchronisation
/// et du cache des paramètres — Marie-Josée, issue #12.
///
/// SQL direct via l'exécuteur drift, sans code généré : la génération
/// build_runner échoue dans l'environnement de développement actuel
/// (« dart compile does not support build hooks »), et la file est petite.
/// Interface de la file locale : implémentation drift ci-dessous,
/// fake mémoire dans les tests (la VM de test n'a pas libsqlite3).
abstract class LocalAttendanceStore {
  Future<void> enqueue(PendingAttendance pending);
  Future<List<PendingAttendance>> pendingList();
  Future<PendingAttendance?> pendingForDay(DateTime day);
  Future<void> removePending(String clientUuid);
  Future<void> markConflict(String clientUuid);
  Future<void> cacheSettings(CompanySettings settings);
  Future<CompanySettings?> cachedSettings();
}

class LocalDatabase implements LocalAttendanceStore {
  LocalDatabase([QueryExecutor? executor]) : _executor = executor ?? _open();

  final QueryExecutor _executor;
  Future<void>? _readyFuture;

  static QueryExecutor _open() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      // Pas d'isolate d'arrière-plan : sur le téléphone de test, son
      // ouverture restait bloquée et la page Présence chargeait sans fin.
      return NativeDatabase(
        File(p.join(dir.path, 'presence_locale.sqlite')),
      );
    });
  }

  Future<void> _ensureReady() {
    // Un seul démarrage partagé : les appels concurrents (sync +
    // cache) attendaient chacun leur ouverture et se bloquaient.
    return _readyFuture ??= _openAndCreateTables();
  }

  Future<void> _openAndCreateTables() async {
    await _executor.ensureOpen(_SchemaUser());
    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS pending_attendances (
        client_uuid TEXT PRIMARY KEY,
        captured_at TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        gps_accuracy REAL,
        biometric_verified INTEGER NOT NULL,
        is_mock_location INTEGER NOT NULL,
        state TEXT NOT NULL DEFAULT 'waiting'
      )''');
    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS cached_values (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');
  }

  // --- File hors ligne ---

  @override
  Future<void> enqueue(PendingAttendance pending) async {
    await _ensureReady();
    await _executor.runCustom(
      'INSERT OR REPLACE INTO pending_attendances VALUES (?,?,?,?,?,?,?,?)',
      [
        pending.clientUuid,
        pending.capturedAt.toIso8601String(),
        pending.latitude,
        pending.longitude,
        pending.gpsAccuracy,
        pending.biometricVerified ? 1 : 0,
        pending.isMockLocation ? 1 : 0,
        pending.state.name,
      ],
    );
  }

  @override
  Future<List<PendingAttendance>> pendingList() async {
    await _ensureReady();
    final rows = await _executor.runSelect(
      'SELECT * FROM pending_attendances ORDER BY captured_at ASC',
      const [],
    );
    return rows.map(_toPending).toList();
  }

  @override
  Future<PendingAttendance?> pendingForDay(DateTime day) async {
    final all = await pendingList();
    for (final item in all) {
      final c = item.capturedAt;
      if (c.year == day.year && c.month == day.month && c.day == day.day) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> removePending(String clientUuid) async {
    await _ensureReady();
    await _executor.runCustom(
      'DELETE FROM pending_attendances WHERE client_uuid = ?',
      [clientUuid],
    );
  }

  @override
  Future<void> markConflict(String clientUuid) async {
    await _ensureReady();
    await _executor.runCustom(
      "UPDATE pending_attendances SET state = 'conflict' WHERE client_uuid = ?",
      [clientUuid],
    );
  }

  PendingAttendance _toPending(Map<String, Object?> row) => PendingAttendance(
    clientUuid: row['client_uuid'] as String,
    capturedAt: DateTime.parse(row['captured_at'] as String),
    latitude: (row['latitude'] as num).toDouble(),
    longitude: (row['longitude'] as num).toDouble(),
    gpsAccuracy: (row['gps_accuracy'] as num?)?.toDouble(),
    biometricVerified: row['biometric_verified'] == 1,
    isMockLocation: row['is_mock_location'] == 1,
    state: row['state'] == 'conflict'
        ? PendingState.conflict
        : PendingState.waiting,
  );

  // --- Cache des paramètres (marquage hors ligne) ---

  @override
  Future<void> cacheSettings(CompanySettings settings) async {
    await _ensureReady();
    await _executor.runCustom(
      'INSERT OR REPLACE INTO cached_values VALUES (?,?)',
      ['company_settings', jsonEncode(settings.toJson())],
    );
  }

  @override
  Future<CompanySettings?> cachedSettings() async {
    await _ensureReady();
    final rows = await _executor.runSelect(
      'SELECT value FROM cached_values WHERE key = ?',
      ['company_settings'],
    );
    if (rows.isEmpty) return null;
    return CompanySettings.fromJson(
      jsonDecode(rows.first['value'] as String) as Map<String, dynamic>,
    );
  }

  Future<void> close() => _executor.close();
}

class _SchemaUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

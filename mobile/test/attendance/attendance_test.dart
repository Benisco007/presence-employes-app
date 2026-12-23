import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/services/biometric_service.dart';
import 'package:presence_employes/core/services/location_service.dart';
import 'package:presence_employes/core/services/sync_service.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/attendance/data/attendance_repository.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';
import 'package:presence_employes/features/attendance/presentation/attendance_home_page.dart';
import 'package:presence_employes/features/attendance/presentation/mark_attendance_page.dart';

import 'fakes.dart';

void main() {
  group('géofence et logique pure', () {
    test('distance haversine : point proche < 100 m, point loin > 1000 m', () {
      final near = haversineMeters(6.3705, 2.3913, 6.3703, 2.3912);
      final far = haversineMeters(6.3800, 2.3912, 6.3703, 2.3912);
      expect(near, lessThan(100));
      expect(far, greaterThan(1000));
    });

    test('statut estimé : tolérance de 10 minutes respectée', () {
      expect(
        estimateLocalStatus(DateTime(2026, 12, 21, 8, 10), testSettings),
        AttendanceStatus.present,
      );
      expect(
        estimateLocalStatus(DateTime(2026, 12, 21, 8, 11), testSettings),
        AttendanceStatus.late,
      );
    });

    test('client_uuid au format UUID v4', () {
      final uuid = generateClientUuid();
      expect(
        uuid,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
    });

    test('libellés de statut en français', () {
      expect(AttendanceStatus.present.label, "À l'heure");
      expect(AttendanceStatus.pending.label, 'En attente de synchronisation');
    });
  });

  group('file hors ligne (drift SQLite mémoire)', () {
    test('enqueue, lecture du jour, suppression', () async {
      final db = memoryDatabase();
      await db.enqueue(samplePending());
      final list = await db.pendingList();
      expect(list, hasLength(1));
      expect(list.first.clientUuid, 'uuid-1');
      expect(await db.pendingForDay(DateTime(2026, 12, 21)), isNotNull);
      expect(await db.pendingForDay(DateTime(2026, 12, 22)), isNull);
      await db.removePending('uuid-1');
      expect(await db.pendingList(), isEmpty);
      await db.close();
    });

    test('cache des paramètres pour le hors ligne', () async {
      final db = memoryDatabase();
      expect(await db.cachedSettings(), isNull);
      await db.cacheSettings(testSettings);
      final cached = await db.cachedSettings();
      expect(cached?.allowedRadiusMeters, 100);
      expect(cached?.expectedArrivalTime, '08:00');
      await db.close();
    });
  });

  group('synchronisation', () {
    test('envoi réussi : la file se vide', () async {
      final db = memoryDatabase();
      await db.enqueue(samplePending());
      final repo = FakeRepository();
      final sync = SyncService(
        repository: repo,
        database: db,
        connectivity: FakeConnectivity(true),
      );
      final report = await sync.syncPendingAttendances();
      expect(report.synced, 1);
      expect(await db.pendingList(), isEmpty);
      await db.close();
    });

    test('conflit 409 : marqué, plus réessayé', () async {
      final db = memoryDatabase();
      await db.enqueue(samplePending());
      final repo = FakeRepository()
        ..submitResult = const SubmitConflict('déjà enregistré');
      final sync = SyncService(
        repository: repo,
        database: db,
        connectivity: FakeConnectivity(true),
      );
      final report = await sync.syncPendingAttendances();
      expect(report.conflicts, 1);
      final list = await db.pendingList();
      expect(list.first.state, PendingState.conflict);
      await sync.syncPendingAttendances();
      expect(repo.submitCalls, 1);
      await db.close();
    });

    test('hors ligne : reste en attente', () async {
      final db = memoryDatabase();
      await db.enqueue(samplePending());
      final repo = FakeRepository()..submitResult = const SubmitOffline();
      final sync = SyncService(
        repository: repo,
        database: db,
        connectivity: FakeConnectivity(false),
      );
      final report = await sync.syncPendingAttendances();
      expect(report.stillWaiting, 1);
      expect(await db.pendingList(), hasLength(1));
      await db.close();
    });

    test('retour de connectivité : synchro automatique', () async {
      final db = memoryDatabase();
      await db.enqueue(samplePending());
      final connectivity = FakeConnectivity(false);
      final sync = SyncService(
        repository: FakeRepository(),
        database: db,
        connectivity: connectivity,
      )..start();
      connectivity.emit(true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await db.pendingList(), isEmpty);
      await sync.stop();
      await db.close();
    });
  });

  group('écran de marquage', () {
    Widget wrap(Widget child) =>
        MaterialApp(theme: AppTheme.light, home: child);

    testWidgets('GPS dans le périmètre puis empreinte : confirmation', (
      tester,
    ) async {
      final db = memoryDatabase();
      await tester.pumpWidget(
        wrap(
          MarkAttendancePage(
            settings: testSettings,
            repository: FakeRepository(),
            database: db,
            locationProvider: FakeLocation(insidePosition()),
            biometric: FakeBiometric(BiometricResult.success),
            connectivity: FakeConnectivity(true),
            now: () => DateTime(2026, 12, 21, 7, 58),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Position confirmée'), findsOneWidget);
      await tester.tap(find.text('Vérifier mon empreinte'));
      await tester.pumpAndSettle();
      expect(find.text('Présence enregistrée'), findsOneWidget);
      expect(find.text("À l'heure"), findsOneWidget);
      await db.close();
    });

    testWidgets('hors périmètre : erreur avec distance et Réessayer', (
      tester,
    ) async {
      final db = memoryDatabase();
      await tester.pumpWidget(
        wrap(
          MarkAttendancePage(
            settings: testSettings,
            repository: FakeRepository(),
            database: db,
            locationProvider: FakeLocation(outsidePosition()),
            biometric: FakeBiometric(BiometricResult.success),
            connectivity: FakeConnectivity(true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hors du périmètre autorisé'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
      await db.close();
    });

    testWidgets('GPS indisponible : message clair', (tester) async {
      final db = memoryDatabase();
      await tester.pumpWidget(
        wrap(
          MarkAttendancePage(
            settings: testSettings,
            repository: FakeRepository(),
            database: db,
            locationProvider: FakeLocation(
              const LocationFailed(LocationError.serviceDisabled),
            ),
            biometric: FakeBiometric(BiometricResult.success),
            connectivity: FakeConnectivity(true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('GPS indisponible'), findsOneWidget);
      await db.close();
    });

    testWidgets('empreinte non reconnue : erreur, pas d\'envoi', (
      tester,
    ) async {
      final db = memoryDatabase();
      final repo = FakeRepository();
      await tester.pumpWidget(
        wrap(
          MarkAttendancePage(
            settings: testSettings,
            repository: repo,
            database: db,
            locationProvider: FakeLocation(insidePosition()),
            biometric: FakeBiometric(BiometricResult.notRecognized),
            connectivity: FakeConnectivity(true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vérifier mon empreinte'));
      await tester.pumpAndSettle();
      expect(find.text('Empreinte non reconnue'), findsOneWidget);
      expect(repo.submitCalls, 0);
      await db.close();
    });

    testWidgets('hors ligne : enregistré sur le téléphone, en attente', (
      tester,
    ) async {
      final db = memoryDatabase();
      await tester.pumpWidget(
        wrap(
          MarkAttendancePage(
            settings: testSettings,
            repository: FakeRepository(),
            database: db,
            locationProvider: FakeLocation(insidePosition()),
            biometric: FakeBiometric(BiometricResult.success),
            connectivity: FakeConnectivity(false),
            now: () => DateTime(2026, 12, 21, 7, 58),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vérifier mon empreinte'));
      await tester.pumpAndSettle();
      expect(
        find.text('Présence enregistrée sur le téléphone'),
        findsOneWidget,
      );
      expect(find.text('En attente de synchronisation'), findsOneWidget);
      expect(await db.pendingList(), hasLength(1));
      await db.close();
    });
  });

  group('accueil employé', () {
    testWidgets('état du jour non marqué + bouton de marquage', (tester) async {
      final db = memoryDatabase();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AttendanceHomePage(
            repository: FakeRepository(),
            database: db,
            connectivity: FakeConnectivity(true),
            employeeName: 'Awa',
            now: () => DateTime(2026, 12, 21, 7, 30),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Présence non marquée'), findsOneWidget);
      expect(find.text('Marquer ma présence'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Marquer ma présence'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        ),
      );
      expect(button.onPressed, isNotNull);
      expect(find.textContaining('Arrivée prévue à 08:00'), findsOneWidget);
      await db.close();
    });

    testWidgets('présence déjà marquée : bouton désactivé', (tester) async {
      final db = memoryDatabase();
      final repo = FakeRepository()
        ..todayRecord = AttendanceRecord(
          clientUuid: 'uuid-serveur',
          capturedAt: DateTime(2026, 12, 21, 7, 58),
          status: AttendanceStatus.present,
        );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AttendanceHomePage(
            repository: repo,
            database: db,
            connectivity: FakeConnectivity(true),
            now: () => DateTime(2026, 12, 21, 9),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Présence déjà marquée'), findsOneWidget);
      expect(find.text('Marquer ma présence'), findsNothing);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Présence déjà marquée'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      await db.close();
    });
  });
}

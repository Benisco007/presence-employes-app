import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/attendance/data/attendance_repository.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';
import 'package:presence_employes/features/history/presentation/history_page.dart';

import '../attendance/fakes.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light, home: child);

  testWidgets('liste des arrivées avec badges de statut', (tester) async {
    final repo = FakeRepository()
      ..historyValue = HistoryResult(
        records: [
          AttendanceRecord(
            clientUuid: 'a',
            capturedAt: DateTime(2026, 12, 21, 7, 58),
            status: AttendanceStatus.present,
          ),
          AttendanceRecord(
            clientUuid: 'b',
            capturedAt: DateTime(2026, 12, 18, 8, 24),
            status: AttendanceStatus.late,
          ),
        ],
        currentPage: 1,
        lastPage: 1,
      );
    await tester.pumpWidget(
      wrap(HistoryPage(repository: repo, now: () => DateTime(2026, 12, 21))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mes arrivées'), findsOneWidget);
    expect(find.text("À l'heure"), findsWidgets);
    expect(find.text('En retard'), findsWidgets);
    expect(find.textContaining('Arrivée à 07:58'), findsOneWidget);
  });

  testWidgets('état vide avec filtres', (tester) async {
    await tester.pumpWidget(
      wrap(
        HistoryPage(
          repository: FakeRepository(),
          now: () => DateTime(2026, 12, 21),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucune arrivée ne correspond'), findsOneWidget);
  });

  testWidgets('erreur réseau : message et Réessayer', (tester) async {
    final repo = FakeRepository()..throwOnRead = true;
    await tester.pumpWidget(
      wrap(HistoryPage(repository: repo, now: () => DateTime(2026, 12, 21))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Impossible de charger'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });
}

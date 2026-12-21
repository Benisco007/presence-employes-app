// Tests reports — Honoré — issue #15 (rapports, statistiques, exports).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/models/app_user.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';
import 'package:presence_employes/features/reports/data/reports_repository.dart';
import 'package:presence_employes/features/reports/domain/report.dart';
import 'package:presence_employes/features/reports/presentation/reports_page.dart';

final _now = DateTime(2026, 12, 21, 9, 30); // lundi

ReportRow _row(
  String name,
  AttendanceStatus status, {
  int day = 21,
  DateTime? arrival,
}) => ReportRow(
  attendanceId: name.hashCode,
  employeeName: name,
  matricule: 'EMP-00${name.length}',
  departmentName: 'Comptabilité',
  date: DateTime(2026, 12, day),
  arrivalAt: arrival,
  status: status,
);

class FakeReportsRepository implements ReportsRepository {
  List<ReportRow> rowsValue = [
    _row(
      'Awa Diallo',
      AttendanceStatus.present,
      arrival: DateTime(2026, 12, 21, 7, 58),
    ),
    _row(
      'Kossi Mensah',
      AttendanceStatus.late,
      arrival: DateTime(2026, 12, 21, 8, 25),
    ),
    _row('Ama Serwaa', AttendanceStatus.absent),
    _row('Yao Kouadio', AttendanceStatus.leave),
  ];
  bool throwOnExport = false;
  final List<ReportRange> reportRanges = [];
  final List<AttendanceStatus?> reportStatuses = [];
  ExportFormat? exportedFormat;

  @override
  Future<List<Department>> departments() async => const [
    Department(id: 1, name: 'Comptabilité'),
    Department(id: 2, name: 'Commercial'),
  ];

  @override
  Future<List<ReportRow>> report({
    required ReportRange range,
    int? departmentId,
    AttendanceStatus? status,
  }) async {
    reportRanges.add(range);
    reportStatuses.add(status);
    if (status == null) return rowsValue;
    return rowsValue.where((r) => r.status == status).toList();
  }

  @override
  Future<ExportedReport> export({
    required ReportRange range,
    required ExportFormat format,
    int? departmentId,
    AttendanceStatus? status,
  }) async {
    if (throwOnExport) {
      throw const ApiException("L'export a échoué côté serveur.");
    }
    exportedFormat = format;
    return ExportedReport(
      bytes: List<int>.filled(2048, 65),
      filename: 'rapport-presence.${format.extension}',
      format: format,
    );
  }
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void _bigSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('logique', () {
    test('périodes : aujourd\'hui, semaine (lundi), mois', () {
      expect(ReportRange.today(_now).from, DateTime(2026, 12, 21));
      expect(ReportRange.thisWeek(_now).from, DateTime(2026, 12, 21));
      expect(
        ReportRange.thisWeek(DateTime(2026, 12, 24)).from,
        DateTime(2026, 12, 21),
      );
      expect(ReportRange.thisMonth(_now).from, DateTime(2026, 12, 1));
      expect(ReportRange.thisMonth(_now).to, DateTime(2026, 12, 21));
    });

    test('statistiques : totaux, taux de présence, ponctualité', () {
      final stats = ReportStats.fromRows([
        _row('A', AttendanceStatus.present),
        _row('B', AttendanceStatus.present),
        _row('C', AttendanceStatus.late),
        _row('D', AttendanceStatus.absent),
        _row('E', AttendanceStatus.leave),
        _row('F', AttendanceStatus.toVerify),
      ]);
      expect(stats.total, 6);
      expect(stats.present, 3);
      expect(stats.expected, 5); // hors congé
      expect(stats.presenceRate, 60);
      expect(stats.punctuality, 67);
    });

    test('ligne tolérante : user imbriqué', () {
      final row = ReportRow.fromJson(const {
        'id': 10,
        'attendance_date': '2026-12-21',
        'captured_at': '2026-12-21T07:58:00+01:00',
        'status': 'present',
        'user': {
          'id': 1,
          'name': 'Awa Diallo',
          'matricule': 'EMP-001',
          'department': {'id': 1, 'name': 'Comptabilité'},
        },
      });
      expect(row.userId, 1);
      expect(row.employeeName, 'Awa Diallo');
      expect(row.departmentName, 'Comptabilité');
      expect(row.arrivalAt?.toUtc(), DateTime.utc(2026, 12, 21, 6, 58));
      expect(row.status, AttendanceStatus.present);
    });

    test('ligne tolérante : user_id + champs dénormalisés, on_leave', () {
      final row = ReportRow.fromJson(const {
        'id': 11,
        'user_id': 2,
        'employee_name': 'Kossi Mensah',
        'department_name': 'Commercial',
        'date': '2026-12-21',
        'arrival_time': '08:25',
        'status': 'on_leave',
      });
      expect(row.userId, 2);
      expect(row.employeeName, 'Kossi Mensah');
      expect(row.departmentName, 'Commercial');
      expect(row.arrivalAt, DateTime(2026, 12, 21, 8, 25));
      expect(row.status, AttendanceStatus.leave);
    });

    test('taille de fichier lisible', () {
      const file = ExportedReport(
        bytes: [1, 2, 3],
        filename: 'rapport.csv',
        format: ExportFormat.csv,
      );
      expect(file.sizeLabel, '3 octets');
    });
  });

  group('page rapports', () {
    testWidgets('statistiques et lignes affichées', (tester) async {
      _bigSurface(tester);
      await tester.pumpWidget(
        _app(ReportsPage(repository: FakeReportsRepository(), now: () => _now)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rapports'), findsOneWidget);
      expect(find.text('Taux de présence'), findsOneWidget);
      // 2 présents sur 3 attendus (1 congé exclu) = 67 %.
      expect(find.text('67 %'), findsOneWidget);
      expect(find.text('Ponctualité'), findsOneWidget);
      expect(find.text('50 %'), findsOneWidget);
      expect(find.text('Répartition des statuts'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsOneWidget);
      expect(find.text('Arrivée 07:58'), findsOneWidget);
      expect(find.text('Exporter en PDF'), findsOneWidget);
      expect(find.text('Exporter en Excel / CSV'), findsOneWidget);
    });

    testWidgets('changement de période recharge le rapport', (tester) async {
      _bigSurface(tester);
      final repo = FakeReportsRepository();
      await tester.pumpWidget(
        _app(ReportsPage(repository: repo, now: () => _now)),
      );
      await tester.pumpAndSettle();
      expect(repo.reportRanges.last.from, DateTime(2026, 12, 1));

      await tester.tap(find.widgetWithText(ChoiceChip, "Aujourd'hui"));
      await tester.pumpAndSettle();
      expect(repo.reportRanges.last.from, DateTime(2026, 12, 21));
      expect(repo.reportRanges.last.to, DateTime(2026, 12, 21));
    });

    testWidgets('filtre statut transmis au repository', (tester) async {
      _bigSurface(tester);
      final repo = FakeReportsRepository();
      await tester.pumpWidget(
        _app(ReportsPage(repository: repo, now: () => _now)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'En retard'));
      await tester.pumpAndSettle();
      expect(repo.reportStatuses.last, AttendanceStatus.late);
      expect(find.text('Kossi Mensah'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsNothing);
    });

    testWidgets('export PDF : dialogue de confirmation avec chemin', (
      tester,
    ) async {
      _bigSurface(tester);
      final repo = FakeReportsRepository();
      ExportedReport? saved;
      await tester.pumpWidget(
        _app(
          ReportsPage(
            repository: repo,
            now: () => _now,
            exportSaver: (file) async {
              saved = file;
              return '/documents/${file.filename}';
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Exporter en PDF'));
      await tester.tap(find.text('Exporter en PDF'));
      await tester.pumpAndSettle();

      expect(repo.exportedFormat, ExportFormat.pdf);
      expect(saved?.filename, 'rapport-presence.pdf');
      expect(find.text('Export terminé'), findsOneWidget);
      expect(find.textContaining('rapport-presence.pdf'), findsWidgets);
      expect(find.textContaining('2,0 Ko'), findsOneWidget);
      expect(
        find.textContaining('/documents/rapport-presence.pdf'),
        findsOneWidget,
      );
    });

    testWidgets('export en échec : message d\'erreur propre', (tester) async {
      _bigSurface(tester);
      final repo = FakeReportsRepository()..throwOnExport = true;
      await tester.pumpWidget(
        _app(ReportsPage(repository: repo, now: () => _now)),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Exporter en Excel / CSV'));
      await tester.tap(find.text('Exporter en Excel / CSV'));
      await tester.pumpAndSettle();

      expect(find.textContaining("Échec de l'export"), findsOneWidget);
      expect(find.text('Export terminé'), findsNothing);
    });

    testWidgets('aucune donnée : état vide, exports désactivés', (
      tester,
    ) async {
      _bigSurface(tester);
      final repo = FakeReportsRepository()..rowsValue = const [];
      await tester.pumpWidget(
        _app(ReportsPage(repository: repo, now: () => _now)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aucune donnée'), findsOneWidget);
      final pdfButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Exporter en PDF'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(pdfButton.onPressed, isNull);
    });
  });
}

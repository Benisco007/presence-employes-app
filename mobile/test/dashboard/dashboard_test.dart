// Tests dashboard — Honoré — issue #15 (tableau de bord RH, fiche
// employé, correction d'une présence).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/models/app_user.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';
import 'package:presence_employes/features/dashboard/data/dashboard_repository.dart';
import 'package:presence_employes/features/dashboard/domain/dashboard.dart';
import 'package:presence_employes/features/dashboard/presentation/dashboard_page.dart';
import 'package:presence_employes/features/dashboard/presentation/employee_detail_page.dart';
import 'package:presence_employes/features/reports/domain/report.dart';

final _now = DateTime(2026, 12, 21, 9, 30); // lundi

const _compta = Department(id: 1, name: 'Comptabilité');
const _commercial = Department(id: 2, name: 'Commercial');

const _awa = AppUser(
  id: 1,
  name: 'Awa Diallo',
  email: 'awa@entreprise.example',
  phone: '+22901000001',
  matricule: 'EMP-001',
  role: UserRole.employee,
  department: _compta,
);
const _kossi = AppUser(
  id: 2,
  name: 'Kossi Mensah',
  email: 'kossi@entreprise.example',
  matricule: 'EMP-002',
  role: UserRole.employee,
  department: _commercial,
);
const _ama = AppUser(
  id: 3,
  name: 'Ama Serwaa',
  email: 'ama@entreprise.example',
  matricule: 'EMP-003',
  role: UserRole.employee,
  department: _compta,
);

class FakeDashboardRepository implements DashboardRepository {
  DashboardCounters countersValue = const DashboardCounters(
    present: 1,
    late: 1,
    absent: 1,
    onLeave: 0,
    toVerify: 1,
  );
  List<AppUser> employeesValue = const [_awa, _kossi, _ama];
  List<Department> departmentsValue = const [_compta, _commercial];
  List<ReportRow> todayValue = [
    ReportRow(
      attendanceId: 10,
      userId: 1,
      employeeName: 'Awa Diallo',
      date: DateTime(2026, 12, 21),
      arrivalAt: DateTime(2026, 12, 21, 7, 58),
      status: AttendanceStatus.present,
    ),
    ReportRow(
      attendanceId: 11,
      userId: 2,
      employeeName: 'Kossi Mensah',
      date: DateTime(2026, 12, 21),
      arrivalAt: DateTime(2026, 12, 21, 8, 25),
      status: AttendanceStatus.late,
    ),
    // Ama (id 3) : aucune ligne du jour → affichée absente.
  ];
  List<EmployeeAttendance> historyValue = [
    EmployeeAttendance(
      id: 11,
      date: DateTime(2026, 12, 21),
      arrivalAt: DateTime(2026, 12, 21, 8, 25),
      status: AttendanceStatus.late,
    ),
    EmployeeAttendance(
      id: 9,
      date: DateTime(2026, 12, 18),
      arrivalAt: DateTime(2026, 12, 18, 7, 55),
      status: AttendanceStatus.present,
    ),
  ];
  bool throwOnLoad = false;
  int correctCalls = 0;
  AttendanceStatus? correctedStatus;
  String? correctedReason;

  @override
  Future<DashboardCounters> counters() async {
    if (throwOnLoad) throw const ApiException('Serveur injoignable.');
    return countersValue;
  }

  @override
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  }) async => employeesValue;

  @override
  Future<List<Department>> departments() async => departmentsValue;

  @override
  Future<List<ReportRow>> todayPresences(DateTime day) async => todayValue;

  @override
  Future<List<EmployeeAttendance>> employeeHistory(
    int employeeId, {
    DateTime? from,
    DateTime? to,
  }) async {
    if (throwOnLoad) throw const ApiException('Serveur injoignable.');
    return historyValue;
  }

  @override
  Future<EmployeeAttendance> correctAttendance(
    int attendanceId, {
    required AttendanceStatus status,
    required String reason,
  }) async {
    correctCalls++;
    correctedStatus = status;
    correctedReason = reason;
    historyValue = [
      for (final entry in historyValue)
        entry.id == attendanceId ? entry.copyWith(status: status) : entry,
    ];
    return EmployeeAttendance(id: attendanceId, status: status);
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
    test('compteurs parsés depuis le contrat', () {
      final counters = DashboardCounters.fromJson(const {
        'present': 12,
        'late': 3,
        'absent': 2,
        'on_leave': 1,
        'to_verify': 1,
      });
      expect(counters.present, 12);
      expect(counters.onLeave, 1);
      expect(counters.total, 19);
    });

    test('liste du jour : croisement employés + lignes, absent déduit', () {
      final rows = buildTodayRows(
        const [_awa, _kossi, _ama],
        [
          ReportRow(
            attendanceId: 10,
            userId: 1,
            date: DateTime(2026, 12, 21),
            arrivalAt: DateTime(2026, 12, 21, 7, 58),
            status: AttendanceStatus.present,
          ),
          // Repli matricule, sans user_id.
          const ReportRow(
            attendanceId: 12,
            matricule: 'EMP-003',
            status: AttendanceStatus.leave,
          ),
        ],
      );
      expect(rows, hasLength(3));
      expect(rows[0].status, AttendanceStatus.present);
      expect(rows[0].arrivalAt, DateTime(2026, 12, 21, 7, 58));
      expect(rows[1].status, AttendanceStatus.absent);
      expect(rows[1].attendanceId, isNull);
      expect(rows[2].status, AttendanceStatus.leave);
    });

    test('employé désactivé exclu de la liste du jour', () {
      const inactive = AppUser(
        id: 9,
        name: 'Ancien Employé',
        email: 'ancien@entreprise.example',
        role: UserRole.employee,
        isActive: false,
      );
      expect(buildTodayRows(const [inactive], const []), isEmpty);
    });
  });

  group('tableau de bord', () {
    testWidgets('compteurs, notice à vérifier et liste du jour', (
      tester,
    ) async {
      _bigSurface(tester);
      await tester.pumpWidget(
        _app(
          DashboardPage(repository: FakeDashboardRepository(), now: () => _now),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tableau de bord'), findsOneWidget);
      expect(find.text('Présents'), findsWidgets);
      expect(find.text('À vérifier'), findsWidgets);
      expect(find.textContaining('1 présence à vérifier'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsOneWidget);
      expect(find.text('Kossi Mensah'), findsOneWidget);
      expect(find.text('Ama Serwaa'), findsOneWidget);
      expect(find.text('Arrivée 07:58'), findsOneWidget);
      expect(find.text('Arrivée 08:25'), findsOneWidget);
      expect(find.text('Absent'), findsWidgets);
    });

    testWidgets('recherche et filtre statut', (tester) async {
      _bigSurface(tester);
      await tester.pumpWidget(
        _app(
          DashboardPage(repository: FakeDashboardRepository(), now: () => _now),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'kossi');
      await tester.pumpAndSettle();
      expect(find.text('Kossi Mensah'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      // Chip « En retard » (la tuile compteur porte le même libellé :
      // on vise le chip dans la rangée de filtres).
      await tester.tap(find.widgetWithText(ChoiceChip, 'En retard'));
      await tester.pumpAndSettle();
      expect(find.text('Kossi Mensah'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsNothing);
      expect(find.text('Ama Serwaa'), findsNothing);
    });

    testWidgets('filtre service', (tester) async {
      _bigSurface(tester);
      await tester.pumpWidget(
        _app(
          DashboardPage(repository: FakeDashboardRepository(), now: () => _now),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Commercial'));
      await tester.pumpAndSettle();
      expect(find.text('Kossi Mensah'), findsOneWidget);
      expect(find.text('Awa Diallo'), findsNothing);
    });

    testWidgets('état erreur avec réessai', (tester) async {
      _bigSurface(tester);
      final repo = FakeDashboardRepository()..throwOnLoad = true;
      await tester.pumpWidget(
        _app(DashboardPage(repository: repo, now: () => _now)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Serveur injoignable.'), findsOneWidget);
      repo.throwOnLoad = false;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Awa Diallo'), findsOneWidget);
    });

    testWidgets('tap employé : callback onOpenEmployee', (tester) async {
      _bigSurface(tester);
      AppUser? opened;
      await tester.pumpWidget(
        _app(
          DashboardPage(
            repository: FakeDashboardRepository(),
            now: () => _now,
            onOpenEmployee: (e) => opened = e,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Awa Diallo'));
      await tester.pumpAndSettle();
      expect(opened?.id, 1);
    });
  });

  group('fiche employé et correction', () {
    testWidgets('infos, historique, motif obligatoire puis correction', (
      tester,
    ) async {
      _bigSurface(tester);
      final repo = FakeDashboardRepository();
      await tester.pumpWidget(
        _app(
          EmployeeDetailPage(
            employee: _kossi,
            repository: repo,
            todayStatus: AttendanceStatus.late,
            todayArrivalAt: DateTime(2026, 12, 21, 8, 25),
            now: () => _now,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fiche employé'), findsOneWidget);
      expect(find.text('EMP-002'), findsOneWidget);
      expect(find.text('Historique de présence'), findsOneWidget);
      expect(find.text('Arrivée à 08:25'), findsWidgets);

      await tester.tap(find.text('Corriger la présence du jour'));
      await tester.pumpAndSettle();
      expect(find.text('Corriger une présence'), findsOneWidget);

      // Motif vide : refusé, aucun appel API.
      await tester.tap(find.text('Enregistrer la correction'));
      await tester.pumpAndSettle();
      expect(
        find.text('Le motif est obligatoire (5 caractères minimum).'),
        findsOneWidget,
      );
      expect(repo.correctCalls, 0);

      // Nouveau statut + motif : correction envoyée, liste rafraîchie.
      await tester.tap(find.text("À l'heure").last);
      await tester.enterText(
        find.byType(TextField),
        'Retard de transport confirmé',
      );
      await tester.tap(find.text('Enregistrer la correction'));
      await tester.pumpAndSettle();

      expect(repo.correctCalls, 1);
      expect(repo.correctedStatus, AttendanceStatus.present);
      expect(repo.correctedReason, 'Retard de transport confirmé');
      expect(find.text('Correction enregistrée'), findsOneWidget);
      expect(find.text('Corriger une présence'), findsNothing);
    });

    testWidgets('historique vide : état vide propre', (tester) async {
      _bigSurface(tester);
      final repo = FakeDashboardRepository()..historyValue = const [];
      await tester.pumpWidget(
        _app(
          EmployeeDetailPage(employee: _ama, repository: repo, now: () => _now),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aucune présence sur la période'), findsOneWidget);
    });
  });
}

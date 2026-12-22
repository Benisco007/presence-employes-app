import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/models/app_user.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/session/session_controller.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';
import 'package:presence_employes/features/director/data/director_repository.dart';
import 'package:presence_employes/features/director/domain/director.dart';
import 'package:presence_employes/features/director/presentation/audit_page.dart';
import 'package:presence_employes/features/director/presentation/departments_page.dart';
import 'package:presence_employes/features/director/presentation/director_home_page.dart';
import 'package:presence_employes/features/director/presentation/employee_form_page.dart';
import 'package:presence_employes/features/director/presentation/employees_page.dart';
import 'package:presence_employes/features/director/presentation/settings_page.dart';

// Tests director — Honoré — issue #16 (espace Directeur).

const compta = Department(id: 1, name: 'Comptabilité');
const logistique = Department(id: 2, name: 'Logistique');

const directorUser = AppUser(
  id: 99,
  name: 'Directeur Test',
  email: 'directeur@entreprise.example',
  matricule: 'EMP-099',
  role: UserRole.director,
  department: compta,
);

class FakeDirectorRepository implements DirectorRepository {
  List<AppUser> employeesData = [
    const AppUser(
      id: 1,
      name: 'Awa Diop',
      email: 'awa@entreprise.example',
      phone: '+2290100000001',
      matricule: 'EMP-001',
      role: UserRole.employee,
      department: compta,
    ),
    const AppUser(
      id: 2,
      name: 'Kofi Mensah',
      email: 'kofi@entreprise.example',
      matricule: 'EMP-002',
      role: UserRole.manager,
      department: logistique,
      isActive: false,
    ),
  ];
  List<Department> departmentsData = [compta, logistique];
  CompanySettings settingsData = const CompanySettings(
    expectedArrivalTime: '08:00',
    lateToleranceMinutes: 10,
    workingDays: [1, 2, 3, 4, 5],
    companyLatitude: 6.3703,
    companyLongitude: 2.3912,
    allowedRadiusMeters: 100,
  );
  List<AuditLogEntry> auditData = [
    AuditLogEntry(
      id: 2,
      authorName: 'Directeur Test',
      action: 'employee.deactivated',
      description: 'Compte désactivé : Kofi Mensah (EMP-002).',
      createdAt: DateTime(2026, 12, 21, 9, 30),
    ),
    AuditLogEntry(
      id: 1,
      authorName: 'Rh Test',
      action: 'settings.updated',
      description: 'Paramètres modifiés : tolérance 10 min.',
      createdAt: DateTime(2026, 12, 20, 15, 0),
    ),
  ];
  DashboardToday dashboardData = const DashboardToday(
    present: 8,
    late: 1,
    absent: 1,
    onLeave: 2,
    toVerify: 1,
  );

  Object? employeesError;
  Object? createError;
  final List<int> deactivatedIds = [];
  final List<int> activatedIds = [];
  EmployeeInput? createdInput;
  EmployeeInput? updatedInput;
  int? updatedId;
  CompanySettings? savedSettings;
  String? createdDepartment;
  (int, String)? updatedDepartment;

  AppUser _withActive(int id, bool active) {
    final e = employeesData.firstWhere((e) => e.id == id);
    final updated = AppUser(
      id: e.id,
      name: e.name,
      email: e.email,
      phone: e.phone,
      matricule: e.matricule,
      role: e.role,
      department: e.department,
      isActive: active,
    );
    employeesData = [for (final x in employeesData) x.id == id ? updated : x];
    return updated;
  }

  @override
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  }) async {
    if (employeesError != null) throw employeesError!;
    return employeesData;
  }

  @override
  Future<AppUser> createEmployee(EmployeeInput input) async {
    if (createError != null) throw createError!;
    createdInput = input;
    return AppUser(
      id: 3,
      name: input.name,
      email: input.email,
      phone: input.phone,
      matricule: 'EMP-003',
      role: input.role,
      department: departmentsData.firstWhere((d) => d.id == input.departmentId),
    );
  }

  @override
  Future<AppUser> updateEmployee(int id, EmployeeInput input) async {
    updatedId = id;
    updatedInput = input;
    return employeesData.firstWhere((e) => e.id == id);
  }

  @override
  Future<AppUser> activateEmployee(int id) async {
    activatedIds.add(id);
    return _withActive(id, true);
  }

  @override
  Future<AppUser> deactivateEmployee(int id) async {
    deactivatedIds.add(id);
    return _withActive(id, false);
  }

  @override
  Future<List<Department>> departments() async => departmentsData;

  @override
  Future<Department> createDepartment(String name) async {
    createdDepartment = name;
    final department = Department(id: 3, name: name);
    departmentsData = [...departmentsData, department];
    return department;
  }

  @override
  Future<Department> updateDepartment(int id, String name) async {
    updatedDepartment = (id, name);
    departmentsData = [
      for (final d in departmentsData)
        d.id == id ? Department(id: id, name: name) : d,
    ];
    return Department(id: id, name: name);
  }

  @override
  Future<CompanySettings> settings() async => settingsData;

  @override
  Future<CompanySettings> updateSettings(CompanySettings settings) async {
    savedSettings = settings;
    settingsData = settings;
    return settings;
  }

  @override
  Future<List<AuditLogEntry>> auditLogs() async => auditData;

  @override
  Future<DashboardToday> dashboardToday() async => dashboardData;
}

Future<void> pumpPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
  await tester.pumpAndSettle();
}

void main() {
  group('modèles', () {
    test('AuditLogEntry tolère user.name, action et description', () {
      final entry = AuditLogEntry.fromJson({
        'id': 7,
        'user': {'id': 4, 'name': 'Awa Diop'},
        'action': 'attendance.corrected',
        'description': "Présence corrigée : absent → à l'heure.",
        'created_at': '2026-12-21T09:30:00+01:00',
      });
      expect(entry.id, 7);
      expect(entry.authorName, 'Awa Diop');
      expect(entry.authorId, 4);
      expect(entry.category, AuditCategory.correction);
      expect(entry.createdAt, isNotNull);
    });

    test('AuditLogEntry tolère user_id, type et message', () {
      final entry = AuditLogEntry.fromJson({
        'id': 8,
        'user_id': 12,
        'type': 'department.created',
        'message': 'Service créé : Logistique.',
      });
      expect(entry.authorName, 'Utilisateur #12');
      expect(entry.category, AuditCategory.department);
      expect(entry.displayText, 'Service créé : Logistique.');
      expect(entry.createdAt, isNull);
    });

    test('AuditLogEntry sans auteur ni description reste lisible', () {
      final entry = AuditLogEntry.fromJson({'action': 'settings.updated'});
      expect(entry.authorName, 'Système');
      expect(entry.category, AuditCategory.settings);
      expect(entry.displayText, 'Settings updated');
    });

    test('DashboardToday calcule le taux de présence', () {
      final today = DashboardToday.fromJson({
        'present': 8,
        'late': 1,
        'absent': 1,
        'on_leave': 2,
        'to_verify': 0,
      });
      expect(today.expected, 10);
      expect(today.presenceRate, 90);
      expect(
        const DashboardToday(
          present: 0,
          late: 0,
          absent: 0,
          onLeave: 0,
          toVerify: 0,
        ).presenceRate,
        0,
      );
    });

    test('EmployeeInput sérialise le contrat, mot de passe en création', () {
      const creation = EmployeeInput(
        name: 'Awa Diop',
        email: 'awa@entreprise.example',
        phone: '+2290100000001',
        role: UserRole.manager,
        departmentId: 2,
        password: 'motdepasse1',
      );
      expect(creation.toJson(), {
        'name': 'Awa Diop',
        'email': 'awa@entreprise.example',
        'phone': '+2290100000001',
        'role': 'manager',
        'department_id': 2,
        'password': 'motdepasse1',
      });
      const edition = EmployeeInput(
        name: 'Awa Diop',
        email: 'awa@entreprise.example',
        role: UserRole.employee,
        departmentId: 1,
      );
      expect(edition.toJson().containsKey('password'), isFalse);
      expect(edition.toJson().containsKey('phone'), isFalse);
    });
  });

  group("vue d'ensemble", () {
    testWidgets('compteurs du jour et navigation par callback', (tester) async {
      final routes = <String>[];
      await pumpPage(
        tester,
        DirectorHomePage(
          repository: FakeDirectorRepository(),
          onNavigate: routes.add,
        ),
      );
      expect(find.text('90 %'), findsOneWidget);
      expect(find.text('Présents'), findsOneWidget);
      expect(find.text('1 présence à vérifier'), findsOneWidget);

      await tester.tap(find.text('Employés'));
      await tester.tap(find.text('Services'));
      await tester.tap(find.text('Paramètres'));
      await tester.tap(find.text("Journal d'audit"));
      expect(routes, ['employees', 'departments', 'settings', 'audit']);
    });
  });

  group('employés', () {
    testWidgets('liste avec badges actif et désactivé', (tester) async {
      await pumpPage(
        tester,
        EmployeesPage(repository: FakeDirectorRepository()),
      );
      expect(find.text('Awa Diop'), findsOneWidget);
      expect(find.text('Kofi Mensah'), findsOneWidget);
      expect(find.text('EMP-001 · Comptabilité'), findsOneWidget);
      expect(find.text('Actif'), findsOneWidget);
      expect(find.text('Désactivé'), findsOneWidget);
      expect(find.text('Nouvel employé'), findsOneWidget);
    });

    testWidgets('recherche filtre la liste', (tester) async {
      await pumpPage(
        tester,
        EmployeesPage(repository: FakeDirectorRepository()),
      );
      await tester.enterText(find.byType(TextField).first, 'kofi');
      await tester.pumpAndSettle();
      expect(find.text('Kofi Mensah'), findsOneWidget);
      expect(find.text('Awa Diop'), findsNothing);
    });

    testWidgets('désactivation demande confirmation puis appelle le dépôt', (
      tester,
    ) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, EmployeesPage(repository: repo));

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('Désactiver ce compte ?'), findsOneWidget);
      expect(repo.deactivatedIds, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Désactiver'));
      await tester.pumpAndSettle();
      expect(repo.deactivatedIds, [1]);
      expect(find.text('Compte désactivé'), findsOneWidget);
      expect(find.text('Désactivé'), findsNWidgets(2));
    });

    testWidgets('annuler la confirmation ne désactive pas', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, EmployeesPage(repository: repo));
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(repo.deactivatedIds, isEmpty);
    });

    testWidgets('erreur serveur affichée avec bouton réessayer', (
      tester,
    ) async {
      final repo = FakeDirectorRepository()
        ..employeesError = const ApiException('Serveur injoignable.');
      await pumpPage(tester, EmployeesPage(repository: repo));
      expect(find.text('Serveur injoignable.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });

  group('formulaire employé', () {
    testWidgets('validation française des champs vides', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, EmployeeFormPage(repository: repo));
      await tester.tap(find.text('Créer le compte'));
      await tester.pumpAndSettle();
      expect(find.text('Saisissez le prénom et le nom.'), findsOneWidget);
      expect(find.text('Saisissez une adresse e-mail valide.'), findsOneWidget);
      expect(
        find.text('Le mot de passe doit contenir au moins 8 caractères.'),
        findsOneWidget,
      );
      expect(repo.createdInput, isNull);
    });

    testWidgets('création valide envoie les données au dépôt', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, EmployeeFormPage(repository: repo));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Nia Fall');
      await tester.enterText(fields.at(1), 'nia@entreprise.example');
      await tester.enterText(fields.at(2), '+2290100000003');
      await tester.enterText(fields.at(3), 'motdepasse1');
      await tester.tap(find.text('Créer le compte'));
      await tester.pumpAndSettle();
      expect(repo.createdInput?.name, 'Nia Fall');
      expect(repo.createdInput?.role, UserRole.employee);
      expect(repo.createdInput?.departmentId, compta.id);
      expect(repo.createdInput?.password, 'motdepasse1');
    });

    testWidgets('erreur 422 affichée sous le champ concerné', (tester) async {
      final repo = FakeDirectorRepository()
        ..createError = const ApiException(
          'Certaines informations sont invalides.',
          statusCode: 422,
          fieldErrors: {
            'email': ['Cette adresse e-mail est déjà utilisée.'],
          },
        );
      await pumpPage(tester, EmployeeFormPage(repository: repo));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Nia Fall');
      await tester.enterText(fields.at(1), 'awa@entreprise.example');
      await tester.enterText(fields.at(3), 'motdepasse1');
      await tester.tap(find.text('Créer le compte'));
      await tester.pumpAndSettle();
      expect(
        find.text('Cette adresse e-mail est déjà utilisée.'),
        findsOneWidget,
      );
    });

    testWidgets('édition : matricule en lecture seule, pas de mot de passe', (
      tester,
    ) async {
      final repo = FakeDirectorRepository();
      await pumpPage(
        tester,
        EmployeeFormPage(repository: repo, employee: repo.employeesData.first),
      );
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('Mot de passe initial'), findsNothing);
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(repo.updatedId, 1);
      expect(repo.updatedInput?.password, isNull);
    });
  });

  group('services', () {
    testWidgets('liste et ajout via dialogue', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, DepartmentsPage(repository: repo));
      expect(find.text('Comptabilité'), findsOneWidget);
      expect(find.text('Logistique'), findsOneWidget);

      await tester.tap(find.text('Ajouter un service'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Commercial');
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await tester.pumpAndSettle();
      expect(repo.createdDepartment, 'Commercial');
      expect(find.text('Commercial'), findsOneWidget);
    });

    testWidgets('nom déjà utilisé refusé dans le dialogue', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, DepartmentsPage(repository: repo));
      await tester.tap(find.text('Ajouter un service'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'logistique');
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Un service porte déjà ce nom.'), findsOneWidget);
      expect(repo.createdDepartment, isNull);
    });
  });

  group('paramètres', () {
    testWidgets('affiche les valeurs et enregistre les modifications', (
      tester,
    ) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, SettingsPage(repository: repo));
      expect(find.text('08:00'), findsOneWidget);
      expect(find.text('10 minutes'), findsOneWidget);
      expect(find.textContaining('rayon de 100 m'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(find.text('15 minutes'), findsOneWidget);

      await tester.tap(find.text('Sam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(repo.savedSettings?.expectedArrivalTime, '08:00');
      expect(repo.savedSettings?.lateToleranceMinutes, 15);
      expect(repo.savedSettings?.workingDays, [1, 2, 3, 4, 5, 6]);
      expect(repo.savedSettings?.companyLatitude, 6.3703);
      expect(repo.savedSettings?.companyLongitude, 2.3912);
      expect(repo.savedSettings?.allowedRadiusMeters, 100);
      expect(find.text('Paramètres enregistrés'), findsOneWidget);
    });

    testWidgets('rayon invalide refusé avant envoi', (tester) async {
      final repo = FakeDirectorRepository();
      await pumpPage(tester, SettingsPage(repository: repo));
      final radiusField = find.widgetWithText(
        TextFormField,
        'Rayon du périmètre (mètres)',
      );
      await tester.enterText(radiusField, '0');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Le rayon doit être supérieur à 0 mètre.'),
        findsOneWidget,
      );
      expect(repo.savedSettings, isNull);
    });
  });

  group("journal d'audit", () {
    testWidgets('liste chronologique avec auteur et date', (tester) async {
      await pumpPage(tester, AuditPage(repository: FakeDirectorRepository()));
      expect(
        find.text('Compte désactivé : Kofi Mensah (EMP-002).'),
        findsOneWidget,
      );
      expect(find.text('Par Directeur Test'), findsOneWidget);
      expect(find.textContaining('21 déc. 2026'), findsOneWidget);
      // La plus récente d'abord.
      final first = tester.getTopLeft(
        find.text('Compte désactivé : Kofi Mensah (EMP-002).'),
      );
      final second = tester.getTopLeft(
        find.text('Paramètres modifiés : tolérance 10 min.'),
      );
      expect(first.dy, lessThan(second.dy));
    });

    testWidgets('filtre par type', (tester) async {
      await pumpPage(tester, AuditPage(repository: FakeDirectorRepository()));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Paramètres'));
      await tester.pumpAndSettle();
      expect(
        find.text('Paramètres modifiés : tolérance 10 min.'),
        findsOneWidget,
      );
      expect(find.textContaining('Compte désactivé'), findsNothing);
    });
  });

  // En dernier : sessionController est global au fichier de test.
  testWidgets('impossible de désactiver son propre compte', (tester) async {
    sessionController.updateUser(directorUser);
    final repo = FakeDirectorRepository();
    repo.employeesData = [directorUser, ...repo.employeesData];
    await pumpPage(tester, EmployeesPage(repository: repo));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text('Désactiver ce compte ?'), findsNothing);
    expect(
      find.text('Vous ne pouvez pas désactiver votre propre compte.'),
      findsOneWidget,
    );
    expect(repo.deactivatedIds, isEmpty);
  });
}

import 'package:flutter/material.dart';

import '../core/models/app_user.dart';
import '../core/session/session_controller.dart';
import '../features/attendance/presentation/attendance_home_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/director/presentation/departments_page.dart';
import '../features/director/presentation/director_home_page.dart';
import '../features/director/presentation/employees_page.dart';
import '../features/history/presentation/history_page.dart';
import '../features/notifications/presentation/notifications_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/reports/presentation/reports_page.dart';
import '../features/requests/presentation/my_requests_page.dart';
import '../features/requests/presentation/team_requests_page.dart';

/// Coquille de navigation par rôle (Mindy, issue #9).
///
/// Barre inférieure adaptée : Employé, Responsable / RH et Directeur
/// n'ont pas les mêmes onglets. Les notifications sont accessibles par
/// la cloche de la barre supérieure pour tous les rôles.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.user, required this.onLoggedOut});

  final AppUser user;
  final VoidCallback onLoggedOut;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _Tab {
  const _Tab(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

class _RoleShellState extends State<RoleShell> {
  int _index = 0;

  List<_Tab> get _tabs {
    final profile = ProfilePage(onLoggedOut: widget.onLoggedOut);
    return switch (widget.user.role) {
      UserRole.employee => [
        _Tab(
          'Accueil',
          Icons.home_outlined,
          AttendanceHomePage(employeeName: widget.user.name),
        ),
        const _Tab('Historique', Icons.history, HistoryPage()),
        const _Tab('Demandes', Icons.event_note_outlined, MyRequestsPage()),
        _Tab('Profil', Icons.person_outline, profile),
      ],
      UserRole.manager => [
        const _Tab(
          'Tableau de bord',
          Icons.dashboard_outlined,
          DashboardPage(),
        ),
        _Tab(
          'Présence',
          Icons.fingerprint,
          AttendanceHomePage(employeeName: widget.user.name),
        ),
        const _Tab(
          'Demandes',
          Icons.fact_check_outlined,
          TeamRequestsPage(),
        ),
        const _Tab('Rapports', Icons.bar_chart_outlined, ReportsPage()),
        _Tab('Profil', Icons.person_outline, profile),
      ],
      UserRole.director => [
        const _Tab('Espace', Icons.business_outlined, DirectorHomePage()),
        const _Tab('Employés', Icons.people_outline, EmployeesPage()),
        const _Tab(
          'Demandes',
          Icons.fact_check_outlined,
          TeamRequestsPage(),
        ),
        const _Tab('Services', Icons.apartment_outlined, DepartmentsPage()),
        _Tab('Profil', Icons.person_outline, profile),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final index = _index.clamp(0, tabs.length - 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[index].label),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsPage(),
              ),
            ),
          ),
        ],
      ),
      // Ne construire que l'onglet visible : IndexedStack lançait les
      // requêtes de tous les onglets en même temps et saturait le
      // serveur local (chargements interminables sur le téléphone).
      body: tabs[index].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    );
  }
}

/// Écran racine : restauration de session, puis connexion ou coquille
/// selon l'état. Un 401 ultérieur nettoie la session et ramène ici.
class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  @override
  void initState() {
    super.initState();
    sessionController.addListener(_onSessionChanged);
    if (sessionController.restoring) {
      sessionController.restore();
    }
  }

  @override
  void dispose() {
    sessionController.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (sessionController.restoring) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final user = sessionController.user;
    if (user == null) {
      return LoginPage(onLoggedIn: (_) => setState(() {}));
    }
    return RoleShell(
      key: ValueKey(user.id),
      user: user,
      onLoggedOut: () => setState(() {}),
    );
  }
}

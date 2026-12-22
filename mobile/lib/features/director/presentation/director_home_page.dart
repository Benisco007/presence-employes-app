import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/director_repository.dart';
import '../domain/director.dart';
import 'audit_page.dart';
import 'departments_page.dart';
import 'employees_page.dart';
import 'settings_page.dart';

/// Espace Directeur (Honoré, issue #16) : vue d'ensemble du jour et accès
/// à la gestion des employés, des services, des paramètres et du journal
/// d'audit. Sans [onNavigate], la navigation se fait en interne
/// (Navigator.push) ; sinon le parent reçoit la route demandée
/// ('employees', 'departments', 'settings', 'audit').
class DirectorHomePage extends StatefulWidget {
  const DirectorHomePage({super.key, this.repository, this.onNavigate});

  final DirectorRepository? repository;
  final void Function(String route)? onNavigate;

  @override
  State<DirectorHomePage> createState() => _DirectorHomePageState();
}

class _DirectorHomePageState extends State<DirectorHomePage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();

  DashboardToday? _today;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final today = await _repository.dashboardToday();
      if (!mounted) return;
      setState(() {
        _today = today;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = toApiException(e).message;
      });
    }
  }

  void _go(String route) {
    final onNavigate = widget.onNavigate;
    if (onNavigate != null) {
      onNavigate(route);
      return;
    }
    final page = switch (route) {
      'employees' => EmployeesPage(repository: _repository),
      'departments' => DepartmentsPage(repository: _repository),
      'settings' => SettingsPage(repository: _repository),
      _ => AuditPage(repository: _repository),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final firstName = sessionController.user?.name.split(' ').first;
    return Scaffold(
      appBar: AppBar(title: const Text('Espace Directeur')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (firstName != null && firstName.isNotEmpty) ...[
              Text(
                'Bonjour, $firstName',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
            ],
            _overviewCard(),
            const SectionTitle("Gestion de l'entreprise"),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                _tile(
                  Icons.people_outline,
                  'Employés',
                  'Comptes et rôles',
                  'employees',
                ),
                _tile(
                  Icons.business_outlined,
                  'Services',
                  'Équipes de l\'entreprise',
                  'departments',
                ),
                _tile(
                  Icons.settings_outlined,
                  'Paramètres',
                  'Horaires et périmètre',
                  'settings',
                ),
                _tile(
                  Icons.receipt_long_outlined,
                  "Journal d'audit",
                  'Actions importantes',
                  'audit',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _overviewCard() {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "VUE D'ENSEMBLE · AUJOURD'HUI",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: Color(0xFF5B625E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatDateFr(DateTime.now()),
            style: const TextStyle(color: Color(0xFF5B625E)),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: LoadingState(message: 'Chargement des compteurs…'),
            )
          else if (_error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Les compteurs du jour sont indisponibles pour le moment.",
                ),
                const SizedBox(height: 4),
                Text(_error!, style: const TextStyle(color: Color(0xFF5B625E))),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                ),
              ],
            )
          else if (_today != null)
            _counters(_today!),
        ],
      ),
    );
  }

  Widget _counters(DashboardToday today) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${today.presenceRate} %',
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w700,
                height: 1,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'de présence sur ${today.expected} attendus',
                  style: const TextStyle(color: Color(0xFF5B625E)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _counter('Présents', today.present),
            _counter('En retard', today.late),
            _counter('Absents', today.absent),
            _counter('En congé', today.onLeave),
          ],
        ),
        if (today.toVerify > 0) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.warning_amber_outlined,
                size: 20,
                color: Color(0xFF8F4B00),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${today.toVerify} présence${today.toVerify > 1 ? 's' : ''} à vérifier',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _counter(String label, int value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F3EE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF5B625E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(IconData icon, String label, String subtitle, String route) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _go(route),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCEBE4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppTheme.primary),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF5B625E)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

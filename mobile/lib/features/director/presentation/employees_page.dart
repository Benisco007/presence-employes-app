import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/director_repository.dart';
import 'employee_form_page.dart';

/// Gestion des employés (Directeur) : liste, recherche, filtres par
/// service et par rôle, activation / désactivation avec confirmation.
/// La création de compte se fait uniquement ici, par le Directeur.
class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key, this.repository});

  final DirectorRepository? repository;

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();

  List<AppUser> _employees = const [];
  List<Department> _departments = const [];
  bool _loading = true;
  String? _error;
  String _query = '';
  int? _departmentId;
  UserRole? _role;
  int? _togglingId;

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
      final employees = await _repository.employees();
      // Les services ne servent qu'au filtre : leur échec ne bloque pas
      // l'affichage de la liste des employés.
      var departments = _departments;
      try {
        departments = await _repository.departments();
      } catch (_) {
        // Filtre par service indisponible, la liste reste affichée.
      }
      if (!mounted) return;
      setState(() {
        _employees = employees;
        _departments = departments;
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

  List<AppUser> get _filtered {
    final q = _query.trim().toLowerCase();
    return _employees.where((e) {
      if (_departmentId != null && e.department?.id != _departmentId) {
        return false;
      }
      if (_role != null && e.role != _role) return false;
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          (e.matricule ?? '').toLowerCase().contains(q) ||
          e.email.toLowerCase().contains(q) ||
          (e.department?.name ?? '').toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openForm([AppUser? employee]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            EmployeeFormPage(repository: _repository, employee: employee),
      ),
    );
    if (changed == true && mounted) _load();
  }

  Future<void> _toggleActive(AppUser employee) async {
    if (employee.id == sessionController.user?.id) {
      showAppSnackBar(
        context,
        'Vous ne pouvez pas désactiver votre propre compte.',
        error: true,
      );
      return;
    }
    final activating = !employee.isActive;
    final confirmed = await confirmAction(
      context,
      title: activating ? 'Réactiver ce compte ?' : 'Désactiver ce compte ?',
      message: activating
          ? '${employee.name} pourra de nouveau se connecter et marquer sa présence.'
          : '${employee.name} ne pourra plus se connecter ni marquer sa présence. Son historique est conservé.',
      confirmLabel: activating ? 'Réactiver' : 'Désactiver',
      destructive: !activating,
    );
    if (!confirmed || !mounted) return;
    setState(() => _togglingId = employee.id);
    try {
      final updated = activating
          ? await _repository.activateEmployee(employee.id)
          : await _repository.deactivateEmployee(employee.id);
      if (!mounted) return;
      setState(() {
        _employees = [
          for (final e in _employees) e.id == updated.id ? updated : e,
        ];
        _togglingId = null;
      });
      showAppSnackBar(
        context,
        activating ? 'Compte réactivé' : 'Compte désactivé',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _togglingId = null);
      showAppSnackBar(context, toApiException(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gestion des employés')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Nouvel employé'),
                ),
                const SizedBox(height: 12),
                SearchField(
                  hint: 'Nom, matricule ou service',
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _departmentFilter()),
                    const SizedBox(width: 12),
                    Expanded(child: _roleFilter()),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _departmentFilter() {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Service',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _departmentId,
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: null, child: Text('Tous')),
            for (final d in _departments)
              DropdownMenuItem(value: d.id, child: Text(d.name)),
          ],
          onChanged: (v) => setState(() => _departmentId = v),
        ),
      ),
    );
  }

  Widget _roleFilter() {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Rôle',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<UserRole?>(
          value: _role,
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: null, child: Text('Tous')),
            for (final r in UserRole.values)
              DropdownMenuItem(value: r, child: Text(r.label)),
          ],
          onChanged: (v) => setState(() => _role = v),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const LoadingState(message: 'Chargement des employés…');
    }
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final list = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyState(
                  icon: Icons.people_outline,
                  title: 'Aucun employé trouvé',
                  message: 'Aucun compte ne correspond à votre recherche.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _employeeCard(list[i]),
            ),
    );
  }

  Widget _employeeCard(AppUser employee) {
    final subtitle = [
      if (employee.matricule != null && employee.matricule!.isNotEmpty)
        employee.matricule!,
      if (employee.department != null) employee.department!.name,
    ].join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openForm(employee),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              UserAvatar(initials: employee.initials, radius: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: employee.isActive
                            ? null
                            : const Color(0xFF5B625E),
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF5B625E),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          employee.role.label,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF5B625E),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppBadge(
                          employee.isActive ? 'Actif' : 'Désactivé',
                          tone: employee.isActive
                              ? BadgeTone.green
                              : BadgeTone.grey,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_togglingId == employee.id)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                Switch(
                  value: employee.isActive,
                  onChanged: (_) => _toggleActive(employee),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

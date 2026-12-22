import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../attendance/domain/attendance.dart';
import '../../attendance/presentation/status_badge.dart';
import '../../reports/domain/report.dart' show ReportRow;
import '../data/dashboard_repository.dart';
import '../domain/dashboard.dart';
import 'employee_detail_page.dart';

/// Filtre statut de la liste du jour. « Présents » regroupe les arrivées
/// à l'heure et en retard (maquette de référence).
enum _StatusFilter {
  all('Tous les statuts'),
  presentGroup('Présents'),
  present("À l'heure"),
  late('En retard'),
  absent('Absent'),
  leave('En congé'),
  toVerify('À vérifier');

  const _StatusFilter(this.label);
  final String label;

  bool matches(EmployeeToday row) => switch (this) {
    _StatusFilter.all => true,
    _StatusFilter.presentGroup => row.isPresent,
    _StatusFilter.present => row.status == AttendanceStatus.present,
    _StatusFilter.late => row.status == AttendanceStatus.late,
    _StatusFilter.absent => row.status == AttendanceStatus.absent,
    _StatusFilter.leave => row.status == AttendanceStatus.leave,
    _StatusFilter.toVerify => row.status == AttendanceStatus.toVerify,
  };
}

/// Tableau de bord Responsable / RH et Directeur (Honoré, issue #15) :
/// compteurs du jour, recherche, filtres service et statut, liste des
/// employés du jour. Arrivée uniquement.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    this.repository,
    this.onOpenEmployee,
    this.now,
  });

  final DashboardRepository? repository;

  /// Si fourni, appelé au tap sur un employé au lieu de pousser la
  /// fiche employé en interne.
  final ValueChanged<AppUser>? onOpenEmployee;
  final DateTime Function()? now;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardRepository _repository =
      widget.repository ?? ApiDashboardRepository();

  bool _loading = true;
  String? _error;
  DashboardCounters? _counters;
  List<Department> _departments = const [];
  List<EmployeeToday> _rows = const [];

  String _query = '';
  int? _departmentId;
  _StatusFilter _statusFilter = _StatusFilter.all;

  DateTime get _now => (widget.now ?? DateTime.now)();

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
      // Compteurs serveur + employés + services + lignes du jour
      // (croisement documenté dans buildTodayRows).
      final results = await Future.wait<Object>([
        _repository.counters(),
        _repository.employees(),
        _repository.departments(),
        _repository.todayPresences(_now),
      ]);
      if (!mounted) return;
      setState(() {
        _counters = results[0] as DashboardCounters;
        _departments = results[2] as List<Department>;
        _rows = buildTodayRows(
          results[1] as List<AppUser>,
          results[3] as List<ReportRow>,
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = toApiException(e).message;
        _loading = false;
      });
    }
  }

  List<EmployeeToday> get _filtered {
    final q = _query.trim().toLowerCase();
    return _rows.where((row) {
      if (_departmentId != null &&
          row.employee.department?.id != _departmentId) {
        return false;
      }
      if (!_statusFilter.matches(row)) return false;
      if (q.isEmpty) return true;
      return row.employee.name.toLowerCase().contains(q) ||
          (row.employee.matricule?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> _openEmployee(EmployeeToday row) async {
    if (widget.onOpenEmployee != null) {
      widget.onOpenEmployee!(row.employee);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => EmployeeDetailPage(
          employee: row.employee,
          repository: _repository,
          todayStatus: row.status,
          todayArrivalAt: row.arrivalAt,
          now: widget.now,
        ),
      ),
    );
    // Une correction a pu changer les compteurs et la liste.
    if (mounted) await _load();
  }

  void _toggleFilter(_StatusFilter filter) {
    setState(
      () =>
          _statusFilter = _statusFilter == filter ? _StatusFilter.all : filter,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const LoadingState(message: 'Chargement du tableau de bord…')
          : _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              color: AppTheme.primary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    formatFrenchDate(_now),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF5B625E),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _CountersGrid(
                    counters: _counters!,
                    activeFilter: _statusFilter,
                    onTap: _toggleFilter,
                  ),
                  if (_counters!.toVerify > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDEFd9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF0D9A8)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_outlined,
                            color: Color(0xFF8F4B00),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${_counters!.toVerify} présence'
                              '${_counters!.toVerify > 1 ? 's' : ''} à '
                              "vérifier. Ouvrez la fiche de l'employé pour "
                              'la confirmer ou la corriger.',
                              style: const TextStyle(color: Color(0xFF8F4B00)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SearchField(
                    hint: 'Rechercher un nom ou un matricule',
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 12),
                  _ChipRow(
                    children: [
                      _FilterChip(
                        label: 'Tous les services',
                        selected: _departmentId == null,
                        onTap: () => setState(() => _departmentId = null),
                      ),
                      for (final department in _departments)
                        _FilterChip(
                          label: department.name,
                          selected: _departmentId == department.id,
                          onTap: () =>
                              setState(() => _departmentId = department.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _ChipRow(
                    children: [
                      for (final filter in _StatusFilter.values)
                        _FilterChip(
                          label: filter.label,
                          selected: _statusFilter == filter,
                          onTap: () => setState(() => _statusFilter = filter),
                        ),
                    ],
                  ),
                  SectionTitle(
                    'Employés du jour',
                    trailing: Text(
                      '${_filtered.length} employé'
                      '${_filtered.length > 1 ? 's' : ''}',
                      style: const TextStyle(color: Color(0xFF5B625E)),
                    ),
                  ),
                  if (_rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: EmptyState(
                        icon: Icons.people_outline,
                        title: 'Aucun employé',
                        message:
                            "Aucun employé actif n'est enregistré pour "
                            "le moment.",
                      ),
                    )
                  else if (_filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          const EmptyState(
                            icon: Icons.search_off_outlined,
                            title: 'Aucun employé trouvé',
                            message:
                                'Modifiez la recherche ou les filtres '
                                'pour afficher des employés.',
                          ),
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _query = '';
                              _departmentId = null;
                              _statusFilter = _StatusFilter.all;
                            }),
                            child: const Text('Réinitialiser les filtres'),
                          ),
                        ],
                      ),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < _filtered.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _EmployeeRow(
                              row: _filtered[i],
                              onTap: () => _openEmployee(_filtered[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _CountersGrid extends StatelessWidget {
  const _CountersGrid({
    required this.counters,
    required this.activeFilter,
    required this.onTap,
  });

  final DashboardCounters counters;
  final _StatusFilter activeFilter;
  final ValueChanged<_StatusFilter> onTap;

  @override
  Widget build(BuildContext context) {
    final tiles = <(String, int, _StatusFilter, Color)>[
      (
        'Présents',
        counters.present,
        _StatusFilter.presentGroup,
        const Color(0xFF2F8A4F),
      ),
      ('En retard', counters.late, _StatusFilter.late, const Color(0xFFD98A1C)),
      (
        'Absents',
        counters.absent,
        _StatusFilter.absent,
        const Color(0xFFC5392F),
      ),
      (
        'En congé',
        counters.onLeave,
        _StatusFilter.leave,
        const Color(0xFF3A73B0),
      ),
      (
        'À vérifier',
        counters.toVerify,
        _StatusFilter.toVerify,
        const Color(0xFF8B928E),
      ),
    ];
    Widget tile((String, int, _StatusFilter, Color) t) {
      final (label, value, filter, accent) = t;
      final selected = activeFilter == filter;
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => onTap(filter),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppTheme.primary : const Color(0xFFE3E3DE),
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 5,
                  height: 52,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$value',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3631),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: tile(tiles[i])),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: tile(tiles[3])),
            const SizedBox(width: 10),
            Expanded(child: tile(tiles[4])),
          ],
        ),
      ],
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: const Color(0xFFDCEBE4),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? AppTheme.primary : const Color(0xFFCFCDC4),
      ),
      labelStyle: TextStyle(
        color: selected ? AppTheme.primary : const Color(0xFF2C3631),
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}

class _EmployeeRow extends StatelessWidget {
  const _EmployeeRow({required this.row, required this.onTap});

  final EmployeeToday row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final employee = row.employee;
    final subtitle = [
      if (employee.matricule != null && employee.matricule!.isNotEmpty)
        employee.matricule!,
      employee.department?.name ?? 'Sans service',
    ].join(' · ');
    return InkWell(
      onTap: onTap,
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
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF5B625E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusBadge(status: row.status),
                const SizedBox(height: 4),
                Text(
                  row.arrivalAt != null
                      ? 'Arrivée ${formatTimeFr(row.arrivalAt!)}'
                      : '—',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF5B625E),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

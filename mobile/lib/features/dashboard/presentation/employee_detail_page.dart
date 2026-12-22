import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../attendance/domain/attendance.dart';
import '../../attendance/presentation/status_badge.dart';
import '../data/dashboard_repository.dart';
import '../domain/dashboard.dart';

/// Fiche employé (Honoré, issue #15) : informations, historique
/// d'arrivée (GET /employees/{id}/attendances) et correction d'une
/// présence (POST /attendances/{id}/correct, motif obligatoire).
class EmployeeDetailPage extends StatefulWidget {
  const EmployeeDetailPage({
    super.key,
    required this.employee,
    this.repository,
    this.todayStatus,
    this.todayArrivalAt,
    this.now,
  });

  final AppUser employee;
  final DashboardRepository? repository;

  /// Statut du jour connu depuis le tableau de bord, si disponible.
  final AttendanceStatus? todayStatus;
  final DateTime? todayArrivalAt;
  final DateTime Function()? now;

  @override
  State<EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends State<EmployeeDetailPage> {
  late final DashboardRepository _repository =
      widget.repository ?? ApiDashboardRepository();

  bool _loading = true;
  String? _error;
  List<EmployeeAttendance> _history = const [];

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
      final today = _now;
      final history = await _repository.employeeHistory(
        widget.employee.id,
        from: today.subtract(const Duration(days: 29)),
        to: today,
      );
      if (!mounted) return;
      setState(() {
        _history = history;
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

  EmployeeAttendance? get _todayEntry {
    final today = _now;
    for (final entry in _history) {
      final d = entry.date;
      if (d != null &&
          d.year == today.year &&
          d.month == today.month &&
          d.day == today.day) {
        return entry;
      }
    }
    return null;
  }

  Future<void> _correct(EmployeeAttendance entry) async {
    if (entry.id == null) return;
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _CorrectionDialog(
        employee: widget.employee,
        entry: entry,
        repository: _repository,
      ),
    );
    if (done == true && mounted) {
      showAppSnackBar(context, 'Correction enregistrée');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final employee = widget.employee;
    final todayEntry = _todayEntry;
    final todayStatus = todayEntry?.status ?? widget.todayStatus;
    final todayArrival = todayEntry?.arrivalAt ?? widget.todayArrivalAt;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche employé'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppTheme.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(initials: employee.initials, radius: 32),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${employee.department?.name ?? 'Sans service'}'
                              ' · ${employee.role.label}',
                              style: const TextStyle(color: Color(0xFF5B625E)),
                            ),
                            const SizedBox(height: 8),
                            AppBadge(
                              employee.isActive ? 'Actif' : 'Désactivé',
                              tone: employee.isActive
                                  ? BadgeTone.green
                                  : BadgeTone.grey,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F3EE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Aujourd'hui",
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF5B625E),
                                ),
                              ),
                              Text(
                                todayArrival != null
                                    ? 'Arrivée à ${formatTimeFr(todayArrival)}'
                                    : "Pas d'arrivée enregistrée",
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (todayStatus != null)
                          StatusBadge(status: todayStatus),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SectionTitle('Informations'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _InfoRow('Matricule', employee.matricule ?? '—'),
                  _InfoRow('Service', employee.department?.name ?? '—'),
                  _InfoRow('Rôle', employee.role.label),
                  _InfoRow('E-mail', employee.email),
                  _InfoRow('Téléphone', employee.phone ?? '—', last: true),
                ],
              ),
            ),
            if (!_loading && _error == null && _history.isNotEmpty) ...[
              const SectionTitle('30 derniers jours'),
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    for (final status in const [
                      AttendanceStatus.present,
                      AttendanceStatus.late,
                      AttendanceStatus.absent,
                      AttendanceStatus.leave,
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${_history.where((e) => e.status == status).length}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              status.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF5B625E),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (todayEntry?.id != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _correct(todayEntry!),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Corriger la présence du jour'),
              ),
            ],
            const SectionTitle('Historique de présence'),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: LoadingState(message: "Chargement de l'historique…"),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: ErrorState(message: _error!, onRetry: _load),
              )
            else if (_history.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'Aucune présence sur la période',
                  message:
                      "Aucune arrivée n'est enregistrée pour cet employé "
                      'sur les 30 derniers jours.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < _history.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _HistoryRow(
                        entry: _history[i],
                        onCorrect: _history[i].id == null
                            ? null
                            : () => _correct(_history[i]),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFE3E3DE))),
            ),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF5B625E)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, this.onCorrect});

  final EmployeeAttendance entry;
  final VoidCallback? onCorrect;

  @override
  Widget build(BuildContext context) {
    final date = entry.date;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date == null ? 'Date inconnue' : formatShortDate(date),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  entry.arrivalAt != null
                      ? 'Arrivée à ${formatTimeFr(entry.arrivalAt!)}'
                      : "Pas d'arrivée enregistrée",
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF5B625E),
                  ),
                ),
              ],
            ),
          ),
          StatusBadge(status: entry.status),
          if (onCorrect != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Corriger cette présence',
              onPressed: onCorrect,
            ),
        ],
      ),
    );
  }
}

/// Dialogue de correction : nouveau statut + motif obligatoire.
/// La correction est tracée dans le journal d'audit côté serveur.
class _CorrectionDialog extends StatefulWidget {
  const _CorrectionDialog({
    required this.employee,
    required this.entry,
    required this.repository,
  });

  final AppUser employee;
  final EmployeeAttendance entry;
  final DashboardRepository repository;

  @override
  State<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends State<_CorrectionDialog> {
  static const _options = [
    AttendanceStatus.present,
    AttendanceStatus.late,
    AttendanceStatus.absent,
    AttendanceStatus.leave,
    AttendanceStatus.toVerify,
  ];

  late AttendanceStatus _status = _options.contains(widget.entry.status)
      ? widget.entry.status
      : AttendanceStatus.present;
  final _reasonController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    if (reason.length < 5) {
      setState(
        () => _error = 'Le motif est obligatoire (5 caractères minimum).',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.correctAttendance(
        widget.entry.id!,
        status: _status,
        reason: reason,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = toApiException(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return AlertDialog(
      title: const Text('Corriger une présence'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.employee.name}'
              '${entry.date == null ? '' : ' · ${formatShortDate(entry.date!)}'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Text(
                  'Statut actuel : ',
                  style: TextStyle(color: Color(0xFF5B625E)),
                ),
                StatusBadge(status: entry.status),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Nouveau statut',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final option in _options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: _busy ? null : () => setState(() => _status = option),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 50),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _status == option
                          ? const Color(0xFFDCEBE4)
                          : Colors.white,
                      border: Border.all(
                        color: _status == option
                            ? AppTheme.primary
                            : const Color(0xFFCFCDC4),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _status == option
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: _status == option
                              ? AppTheme.primary
                              : const Color(0xFF8B928E),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          option.label,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Motif de la correction',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              enabled: !_busy,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: const InputDecoration(
                hintText:
                    'Ex. : retard de transport confirmé par le '
                    'responsable de service',
                helperText:
                    'Obligatoire. Le motif est visible dans le '
                    "journal d'audit.",
                helperMaxLines: 2,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFFA3261D))),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Enregistrer la correction'),
        ),
      ],
    );
  }
}

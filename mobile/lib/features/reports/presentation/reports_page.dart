import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../attendance/domain/attendance.dart';
import '../../attendance/presentation/status_badge.dart';
import '../data/reports_repository.dart';
import '../domain/report.dart';

/// Enregistre un export téléchargé et renvoie le chemin du fichier
/// (null si l'enregistrement local a échoué). Injectable pour les tests.
typedef ExportSaver = Future<String?> Function(ExportedReport file);

/// Écriture par défaut dans le dossier documents de l'application
/// (path_provider, déjà en dépendance). Limite assumée : sans
/// dépendance de partage supplémentaire, le fichier reste dans le
/// dossier privé de l'app ; on affiche son nom, sa taille et son
/// chemin dans un dialogue de confirmation.
Future<String?> saveExportToDocuments(ExportedReport file) async {
  final dir = await getApplicationDocumentsDirectory();
  final path = p.join(dir.path, file.filename);
  await File(path).writeAsBytes(file.bytes, flush: true);
  return path;
}

enum _Period {
  today("Aujourd'hui"),
  week('Cette semaine'),
  month('Ce mois'),
  custom('Personnalisée');

  const _Period(this.label);
  final String label;
}

/// Rapports de présence (Honoré, issue #15) : période, filtres service
/// et statut, statistiques, lignes du rapport, exports PDF et CSV.
/// Arrivée uniquement.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, this.repository, this.now, this.exportSaver});

  final ReportsRepository? repository;
  final DateTime Function()? now;
  final ExportSaver? exportSaver;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  static const _maxDisplayedRows = 100;

  late final ReportsRepository _repository =
      widget.repository ?? ApiReportsRepository();
  late final ExportSaver _exportSaver =
      widget.exportSaver ?? saveExportToDocuments;

  _Period _period = _Period.month;
  late DateTime _customFrom;
  late DateTime _customTo;
  int? _departmentId;
  AttendanceStatus? _status;

  bool _loading = true;
  String? _error;
  List<Department> _departments = const [];
  List<ReportRow> _rows = const [];
  ExportFormat? _exporting;

  DateTime get _now => (widget.now ?? DateTime.now)();

  ReportRange get _range => switch (_period) {
    _Period.today => ReportRange.today(_now),
    _Period.week => ReportRange.thisWeek(_now),
    _Period.month => ReportRange.thisMonth(_now),
    _Period.custom => ReportRange(from: _customFrom, to: _customTo),
  };

  @override
  void initState() {
    super.initState();
    final today = _now;
    _customFrom = DateTime(today.year, today.month, 1);
    _customTo = DateTime(today.year, today.month, today.day);
    _load(withDepartments: true);
  }

  Future<void> _load({bool withDepartments = false}) async {
    if (!_range.isValid) {
      setState(() {
        _loading = false;
        _error = 'La date de début doit être avant la date de fin.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (withDepartments) {
        final results = await Future.wait<Object>([
          _repository.departments(),
          _repository.report(
            range: _range,
            departmentId: _departmentId,
            status: _status,
          ),
        ]);
        if (!mounted) return;
        setState(() {
          _departments = results[0] as List<Department>;
          _rows = results[1] as List<ReportRow>;
          _loading = false;
        });
      } else {
        final rows = await _repository.report(
          range: _range,
          departmentId: _departmentId,
          status: _status,
        );
        if (!mounted) return;
        setState(() {
          _rows = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = toApiException(e).message;
        _loading = false;
      });
    }
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? _customFrom : _customTo;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(_now.year - 5),
      lastDate: _now,
      helpText: isFrom ? 'Date de début' : 'Date de fin',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _customFrom = picked;
      } else {
        _customTo = picked;
      }
    });
    await _load();
  }

  Future<void> _export(ExportFormat format) async {
    setState(() => _exporting = format);
    try {
      final file = await _repository.export(
        range: _range,
        format: format,
        departmentId: _departmentId,
        status: _status,
      );
      String? savedPath;
      try {
        savedPath = await _exportSaver(file);
      } catch (_) {
        savedPath = null;
      }
      if (!mounted) return;
      setState(() => _exporting = null);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export terminé'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                file.filename,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text('Taille : ${file.sizeLabel}'),
              const SizedBox(height: 6),
              if (savedPath != null)
                Text(
                  'Enregistré dans le dossier de l\'application :\n'
                  '$savedPath',
                )
              else
                const Text(
                  "Le fichier a été téléchargé mais n'a pas pu être "
                  "enregistré sur l'appareil.",
                ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _exporting = null);
      showAppSnackBar(
        context,
        "Échec de l'export : ${toApiException(e).message}",
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ReportStats.fromRows(_rows);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rapports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
            onPressed: _loading ? null : () => _load(withDepartments: true),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(withDepartments: true),
        color: AppTheme.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'PÉRIODE',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: Color(0xFF5B625E),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final period in _Period.values) ...[
                    if (period != _Period.values.first)
                      const SizedBox(width: 8),
                    _ReportChip(
                      label: period.label,
                      selected: _period == period,
                      onTap: () {
                        setState(() => _period = period);
                        _load();
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (_period == _Period.custom) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isFrom: true),
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text('Du ${formatDateFr(_customFrom)}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isFrom: false),
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text('Au ${formatDateFr(_customTo)}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                'Du ${formatDateFr(_range.from)} au ${formatDateFr(_range.to)}',
                style: const TextStyle(color: Color(0xFF5B625E)),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Service',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              initialValue: _departmentId,
              decoration: const InputDecoration(isDense: true),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Tous les services'),
                ),
                for (final department in _departments)
                  DropdownMenuItem<int?>(
                    value: department.id,
                    child: Text(department.name),
                  ),
              ],
              onChanged: (value) {
                setState(() => _departmentId = value);
                _load();
              },
            ),
            const SizedBox(height: 14),
            const Text('Statut', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ReportChip(
                    label: 'Tous les statuts',
                    selected: _status == null,
                    onTap: () {
                      setState(() => _status = null);
                      _load();
                    },
                  ),
                  for (final status in const [
                    AttendanceStatus.present,
                    AttendanceStatus.late,
                    AttendanceStatus.absent,
                    AttendanceStatus.leave,
                    AttendanceStatus.toVerify,
                  ]) ...[
                    const SizedBox(width: 8),
                    _ReportChip(
                      label: status.label,
                      selected: _status == status,
                      onTap: () {
                        setState(() => _status = status);
                        _load();
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: LoadingState(message: 'Chargement du rapport…'),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: ErrorState(
                  message: _error!,
                  onRetry: () => _load(withDepartments: true),
                ),
              )
            else if (_rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: EmptyState(
                  icon: Icons.bar_chart_outlined,
                  title: 'Aucune donnée',
                  message:
                      "Aucune présence n'est disponible pour ces filtres "
                      'sur cette période.',
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Taux de présence',
                      value: '${stats.presenceRate} %',
                      detail:
                          '${stats.present} présences sur '
                          '${stats.expected} attendues',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      label: 'Ponctualité',
                      value: '${stats.punctuality} %',
                      detail: "${stats.onTime} arrivées à l'heure",
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Répartition des statuts',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _StatusBar(
                      label: "À l'heure",
                      value: stats.onTime,
                      max: stats.total,
                      color: const Color(0xFF2F8A4F),
                    ),
                    _StatusBar(
                      label: 'En retard',
                      value: stats.late,
                      max: stats.total,
                      color: const Color(0xFFD98A1C),
                    ),
                    _StatusBar(
                      label: 'Absent',
                      value: stats.absent,
                      max: stats.total,
                      color: const Color(0xFFC5392F),
                    ),
                    _StatusBar(
                      label: 'En congé',
                      value: stats.leave,
                      max: stats.total,
                      color: const Color(0xFF3A73B0),
                    ),
                    _StatusBar(
                      label: 'À vérifier',
                      value: stats.toVerify,
                      max: stats.total,
                      color: const Color(0xFF8B928E),
                      last: true,
                    ),
                    if (_status != null) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Statistiques calculées sur les lignes du statut '
                        'sélectionné.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF5B625E),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SectionTitle(
                'Lignes du rapport',
                trailing: Text(
                  '${_rows.length} ligne${_rows.length > 1 ? 's' : ''}',
                  style: const TextStyle(color: Color(0xFF5B625E)),
                ),
              ),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (
                      var i = 0;
                      i < _rows.length && i < _maxDisplayedRows;
                      i++
                    ) ...[
                      if (i > 0) const Divider(height: 1),
                      _ReportRowTile(row: _rows[i]),
                    ],
                  ],
                ),
              ),
              if (_rows.length > _maxDisplayedRows) ...[
                const SizedBox(height: 8),
                Text(
                  '$_maxDisplayedRows premières lignes affichées sur '
                  '${_rows.length}. Exportez le rapport pour le détail '
                  'complet.',
                  style: const TextStyle(color: Color(0xFF5B625E)),
                ),
              ],
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _exporting != null || _rows.isEmpty || _loading
                  ? null
                  : () => _export(ExportFormat.pdf),
              icon: _exporting == ExportFormat.pdf
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_outlined),
              label: const Text('Exporter en PDF'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _exporting != null || _rows.isEmpty || _loading
                  ? null
                  : () => _export(ExportFormat.csv),
              icon: _exporting == ExportFormat.csv
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
              label: const Text('Exporter en Excel / CSV'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: AppTheme.primary,
                side: const BorderSide(color: AppTheme.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportChip extends StatelessWidget {
  const _ReportChip({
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

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF5B625E))),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF5B625E)),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    this.last = false,
  });

  final String label;
  final int value;
  final int max;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final fraction = max > 0 ? value / max : 0.0;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(
                '$value',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 9,
              backgroundColor: const Color(0xFFEEEDE7),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportRowTile extends StatelessWidget {
  const _ReportRowTile({required this.row});

  final ReportRow row;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (row.date != null) formatDateFr(row.date!),
      if (row.departmentName != null && row.departmentName!.isNotEmpty)
        row.departmentName!,
      if (row.matricule != null && row.matricule!.isNotEmpty) row.matricule!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          UserAvatar(initials: row.initials, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.employeeName.isEmpty ? 'Employé' : row.employeeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
                style: const TextStyle(fontSize: 13, color: Color(0xFF5B625E)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

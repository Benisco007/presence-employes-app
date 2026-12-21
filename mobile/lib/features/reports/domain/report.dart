import '../../attendance/domain/attendance.dart';

/// Modèles des rapports de présence (Honoré, issue #15).
/// Contrat : docs/api.md — GET /reports, GET /reports/export.
/// Présence à l'arrivée uniquement.

enum ExportFormat {
  pdf('pdf', 'PDF'),
  csv('csv', 'Excel / CSV');

  const ExportFormat(this.apiValue, this.label);
  final String apiValue;
  final String label;

  String get extension => apiValue;
}

/// Période de rapport (dates incluses, sans heure).
class ReportRange {
  const ReportRange({required this.from, required this.to});

  final DateTime from;
  final DateTime to;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  factory ReportRange.today(DateTime now) =>
      ReportRange(from: _day(now), to: _day(now));

  /// Du lundi de la semaine en cours à aujourd'hui.
  factory ReportRange.thisWeek(DateTime now) {
    final today = _day(now);
    return ReportRange(
      from: today.subtract(Duration(days: today.weekday - 1)),
      to: today,
    );
  }

  /// Du 1er du mois en cours à aujourd'hui.
  factory ReportRange.thisMonth(DateTime now) =>
      ReportRange(from: DateTime(now.year, now.month, 1), to: _day(now));

  bool get isValid => !from.isAfter(to);
}

/// Une ligne de rapport : un employé, un jour, un statut d'arrivée.
///
/// Le back-end (Emma) n'est pas encore codé : le parsing est tolérant
/// aux formes plausibles de GET /reports — objet présence avec `user`
/// imbriqué, ou simple `user_id` + champs dénormalisés
/// (`employee_name`, `department_name`…).
class ReportRow {
  const ReportRow({
    required this.status,
    this.attendanceId,
    this.userId,
    this.employeeName = '',
    this.matricule,
    this.departmentId,
    this.departmentName,
    this.date,
    this.arrivalAt,
  });

  final int? attendanceId;
  final int? userId;
  final String employeeName;
  final String? matricule;
  final int? departmentId;
  final String? departmentName;
  final DateTime? date;
  final DateTime? arrivalAt;
  final AttendanceStatus status;

  String get initials {
    final parts = employeeName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory ReportRow.fromJson(Map<String, dynamic> json) {
    final user = _asMap(json['user'] ?? json['employee']);
    final department = _asMap(user?['department'] ?? json['department']);
    final date = DateTime.tryParse(
      (json['attendance_date'] ?? json['date'] ?? '') as String? ?? '',
    );
    return ReportRow(
      attendanceId: (json['id'] as num?)?.toInt(),
      userId:
          (json['user_id'] as num?)?.toInt() ?? (user?['id'] as num?)?.toInt(),
      employeeName:
          (user?['name'] ?? json['employee_name'] ?? json['name'] ?? '')
              as String,
      matricule: (user?['matricule'] ?? json['matricule']) as String?,
      departmentId:
          (json['department_id'] as num?)?.toInt() ??
          (department?['id'] as num?)?.toInt(),
      departmentName:
          (department?['name'] ?? json['department_name']) as String?,
      date: date,
      arrivalAt: _parseArrival(json, date),
      status: parseAttendanceStatus(json['status'] as String?),
    );
  }
}

/// Statut API → [AttendanceStatus], en tolérant `on_leave` (compteur du
/// tableau de bord) en plus de `leave` (objet présence du contrat).
AttendanceStatus parseAttendanceStatus(String? value) {
  if (value == 'on_leave') return AttendanceStatus.leave;
  return AttendanceStatus.fromApi(value);
}

Map<String, dynamic>? _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : null;

DateTime? _parseArrival(Map<String, dynamic> json, DateTime? date) {
  final raw =
      (json['captured_at'] ?? json['arrival_at'] ?? json['arrived_at'])
          as String?;
  if (raw != null && raw.isNotEmpty) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed;
  }
  // Heure seule (« 07:58 » ou « 07:58:00 ») combinée à la date du jour.
  final time = (json['arrival_time'] ?? json['time']) as String?;
  if (time != null && date != null) {
    final parts = time.split(':');
    final hour = int.tryParse(parts.first);
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (hour != null && minute != null) {
      return DateTime(date.year, date.month, date.day, hour, minute);
    }
  }
  return null;
}

/// Extrait une liste d'objets JSON d'une réponse du contrat, en tolérant
/// `data: [...]`, `data: { data: [...] }` (pagination Laravel) et les
/// clés `items` / `results`.
List<Map<String, dynamic>> extractJsonList(dynamic data) {
  if (data is List<dynamic>) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  if (data is Map<String, dynamic>) {
    for (final key in const ['data', 'items', 'results']) {
      final nested = data[key];
      if (nested is List<dynamic>) {
        return nested.whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return const [];
}

/// Statistiques calculées côté client à partir des lignes du rapport.
class ReportStats {
  const ReportStats({
    required this.total,
    required this.onTime,
    required this.late,
    required this.absent,
    required this.leave,
    required this.toVerify,
  });

  factory ReportStats.fromRows(List<ReportRow> rows) {
    int count(AttendanceStatus s) => rows.where((r) => r.status == s).length;
    return ReportStats(
      total: rows.length,
      onTime: count(AttendanceStatus.present),
      late: count(AttendanceStatus.late),
      absent: count(AttendanceStatus.absent),
      leave: count(AttendanceStatus.leave),
      toVerify: count(AttendanceStatus.toVerify),
    );
  }

  final int total;
  final int onTime;
  final int late;
  final int absent;
  final int leave;
  final int toVerify;

  /// Arrivées enregistrées (à l'heure + en retard).
  int get present => onTime + late;

  /// Présences attendues : total hors congés.
  int get expected => total - leave;

  /// Taux de présence en % (0 si rien n'est attendu).
  int get presenceRate => expected > 0 ? (present / expected * 100).round() : 0;

  /// Part des arrivées à l'heure parmi les présents, en %.
  int get punctuality => present > 0 ? (onTime / present * 100).round() : 0;
}

/// Fichier d'export téléchargé (bytes en mémoire).
class ExportedReport {
  const ExportedReport({
    required this.bytes,
    required this.filename,
    required this.format,
  });

  final List<int> bytes;
  final String filename;
  final ExportFormat format;

  String get sizeLabel {
    final size = bytes.length;
    if (size < 1024) return '$size octets';
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1).replaceAll('.', ',')} Ko';
    }
    return '${(size / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} Mo';
  }
}

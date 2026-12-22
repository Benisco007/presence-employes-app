import '../../../core/models/app_user.dart';
import '../../attendance/domain/attendance.dart';
import '../../reports/domain/report.dart';

/// Modèles du tableau de bord RH (Honoré, issue #15).
/// Contrat : docs/api.md — GET /dashboard/today, GET /employees,
/// GET /departments, GET /employees/{id}/attendances,
/// POST /attendances/{id}/correct. Présence à l'arrivée uniquement.

/// Compteurs du jour (GET /dashboard/today), affichés tels que le
/// serveur les renvoie.
class DashboardCounters {
  const DashboardCounters({
    required this.present,
    required this.late,
    required this.absent,
    required this.onLeave,
    required this.toVerify,
  });

  final int present;
  final int late;
  final int absent;
  final int onLeave;
  final int toVerify;

  int get total => present + late + absent + onLeave + toVerify;

  factory DashboardCounters.fromJson(Map<String, dynamic> json) {
    int value(String key, [String? fallback]) =>
        ((json[key] ?? (fallback == null ? null : json[fallback])) as num?)
            ?.toInt() ??
        0;
    return DashboardCounters(
      present: value('present'),
      late: value('late'),
      absent: value('absent'),
      onLeave: value('on_leave', 'leave'),
      toVerify: value('to_verify'),
    );
  }
}

/// Un employé dans la liste du jour, avec son statut d'arrivée.
class EmployeeToday {
  const EmployeeToday({
    required this.employee,
    required this.status,
    this.attendanceId,
    this.arrivalAt,
  });

  final AppUser employee;
  final AttendanceStatus status;

  /// Id de la présence du jour, si une ligne existe côté serveur
  /// (nécessaire pour une correction). Null si le statut est déduit.
  final int? attendanceId;
  final DateTime? arrivalAt;

  bool get isPresent =>
      status == AttendanceStatus.present || status == AttendanceStatus.late;
}

/// Construit la liste du jour.
///
/// Choix documenté : le contrat n'a pas d'endpoint « liste détaillée du
/// jour ». On croise donc GET /employees (tous les employés actifs) avec
/// GET /reports?from=aujourd'hui&to=aujourd'hui (lignes du jour, parsing
/// tolérant : `user` imbriqué ou `user_id`, repli sur le matricule).
/// Un employé sans ligne du jour est affiché « Absent » (pas d'arrivée
/// enregistrée) ; si le back-end émet des lignes congé/absence, elles
/// sont reprises telles quelles.
List<EmployeeToday> buildTodayRows(
  List<AppUser> employees,
  List<ReportRow> todayRows,
) {
  final byUserId = <int, ReportRow>{};
  final byMatricule = <String, ReportRow>{};
  for (final row in todayRows) {
    if (row.userId != null) byUserId[row.userId!] = row;
    if (row.matricule != null && row.matricule!.isNotEmpty) {
      byMatricule[row.matricule!] = row;
    }
  }
  return [
    for (final employee in employees.where((e) => e.isActive))
      () {
        final row =
            byUserId[employee.id] ??
            (employee.matricule == null
                ? null
                : byMatricule[employee.matricule]);
        return EmployeeToday(
          employee: employee,
          status: row?.status ?? AttendanceStatus.absent,
          attendanceId: row?.attendanceId,
          arrivalAt: row?.arrivalAt,
        );
      }(),
  ];
}

/// Une présence dans l'historique d'un employé
/// (GET /employees/{id}/attendances). Contrairement à
/// [AttendanceRecord], l'heure d'arrivée peut être absente
/// (jour d'absence ou de congé).
class EmployeeAttendance {
  const EmployeeAttendance({
    required this.status,
    this.id,
    this.date,
    this.arrivalAt,
  });

  final int? id;
  final DateTime? date;
  final DateTime? arrivalAt;
  final AttendanceStatus status;

  factory EmployeeAttendance.fromJson(Map<String, dynamic> json) {
    final row = ReportRow.fromJson(json);
    return EmployeeAttendance(
      id: row.attendanceId,
      date: row.date ?? row.arrivalAt,
      arrivalAt: row.arrivalAt,
      status: row.status,
    );
  }

  EmployeeAttendance copyWith({AttendanceStatus? status}) => EmployeeAttendance(
    id: id,
    date: date,
    arrivalAt: arrivalAt,
    status: status ?? this.status,
  );
}

import 'package:dio/dio.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_widgets.dart' show formatApiDate;
import '../../attendance/domain/attendance.dart';
import '../../reports/domain/report.dart';
import '../domain/dashboard.dart';

/// Accès aux données du tableau de bord (Honoré, issue #15).
/// Contrat : docs/api.md. Le back-end Emma/Fortuné n'est pas encore
/// codé : on code contre le contrat, erreurs françaises via
/// [ApiException].
abstract class DashboardRepository {
  /// GET /dashboard/today
  Future<DashboardCounters> counters();

  /// GET /employees?search=&department_id=&role=
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  });

  /// GET /departments
  Future<List<Department>> departments();

  /// Lignes de présence du jour, via GET /reports?from=jour&to=jour
  /// (pas d'endpoint dédié dans le contrat — voir [buildTodayRows]).
  Future<List<ReportRow>> todayPresences(DateTime day);

  /// GET /employees/{id}/attendances?from=&to=
  Future<List<EmployeeAttendance>> employeeHistory(
    int employeeId, {
    DateTime? from,
    DateTime? to,
  });

  /// POST /attendances/{id}/correct { status, reason } — motif
  /// obligatoire, correction tracée dans le journal d'audit côté serveur.
  Future<EmployeeAttendance> correctAttendance(
    int attendanceId, {
    required AttendanceStatus status,
    required String reason,
  });
}

class ApiDashboardRepository implements DashboardRepository {
  ApiDashboardRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

  @override
  Future<DashboardCounters> counters() async {
    try {
      final res = await _dio.get<dynamic>('/dashboard/today');
      return DashboardCounters.fromJson(asJsonMap(unwrapData(res)));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/employees',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
          'department_id': ?departmentId,
          if (role != null) 'role': role.apiValue,
        },
      );
      return extractJsonList(unwrapData(res)).map(AppUser.fromJson).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<List<Department>> departments() async {
    try {
      final res = await _dio.get<dynamic>('/departments');
      return extractJsonList(unwrapData(res)).map(Department.fromJson).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<List<ReportRow>> todayPresences(DateTime day) async {
    try {
      final res = await _dio.get<dynamic>(
        '/reports',
        queryParameters: {'from': formatApiDate(day), 'to': formatApiDate(day)},
      );
      return extractJsonList(unwrapData(res)).map(ReportRow.fromJson).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<List<EmployeeAttendance>> employeeHistory(
    int employeeId, {
    DateTime? from,
    DateTime? to,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/employees/$employeeId/attendances',
        queryParameters: {
          if (from != null) 'from': formatApiDate(from),
          if (to != null) 'to': formatApiDate(to),
        },
      );
      final rows = extractJsonList(
        unwrapData(res),
      ).map(EmployeeAttendance.fromJson).toList();
      rows.sort(
        (a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)),
      );
      return rows;
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<EmployeeAttendance> correctAttendance(
    int attendanceId, {
    required AttendanceStatus status,
    required String reason,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/attendances/$attendanceId/correct',
        data: {'status': status.apiValue, 'reason': reason},
      );
      final data = unwrapData(res);
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return EmployeeAttendance.fromJson(data);
      }
      // Réponse sans corps exploitable : la correction est acceptée,
      // on renvoie le statut demandé (la liste sera rechargée).
      return EmployeeAttendance(id: attendanceId, status: status);
    } catch (e) {
      throw toApiException(e);
    }
  }
}

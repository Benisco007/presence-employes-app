import 'package:dio/dio.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../attendance/domain/attendance.dart';
import '../domain/director.dart';

/// Accès aux données de l'espace Directeur (Honoré, issue #16).
/// Contrat : docs/api.md. Les erreurs sont des [ApiException] en français,
/// avec erreurs par champ pour les 422.
abstract class DirectorRepository {
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  });
  Future<AppUser> createEmployee(EmployeeInput input);
  Future<AppUser> updateEmployee(int id, EmployeeInput input);
  Future<AppUser> activateEmployee(int id);
  Future<AppUser> deactivateEmployee(int id);

  Future<List<Department>> departments();
  Future<Department> createDepartment(String name);
  Future<Department> updateDepartment(int id, String name);

  Future<CompanySettings> settings();
  Future<CompanySettings> updateSettings(CompanySettings settings);

  Future<List<AuditLogEntry>> auditLogs();
  Future<DashboardToday> dashboardToday();
}

/// Implémentation API (jeton Sanctum via ApiClient).
///
/// Employés, services et journal d'audit ne sont pas encore codés côté
/// serveur : on code contre le contrat, les erreurs restent propres.
/// Les paramètres, eux, sont déjà réels côté serveur.
class ApiDirectorRepository implements DirectorRepository {
  ApiDirectorRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<List<AppUser>> employees({
    String? search,
    int? departmentId,
    UserRole? role,
  }) => _guard(() async {
    final res = await _dio.get<dynamic>(
      '/employees',
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        'department_id': ?departmentId,
        if (role != null) 'role': role.apiValue,
      },
    );
    return asJsonList(unwrapData(res)).map(AppUser.fromJson).toList();
  });

  @override
  Future<AppUser> createEmployee(EmployeeInput input) => _guard(() async {
    final res = await _dio.post<dynamic>('/employees', data: input.toJson());
    return AppUser.fromJson(asJsonMap(unwrapData(res)));
  });

  @override
  Future<AppUser> updateEmployee(int id, EmployeeInput input) =>
      _guard(() async {
        final res = await _dio.put<dynamic>(
          '/employees/$id',
          data: input.toJson(),
        );
        return AppUser.fromJson(asJsonMap(unwrapData(res)));
      });

  @override
  Future<AppUser> activateEmployee(int id) => _setActive(id, true);

  @override
  Future<AppUser> deactivateEmployee(int id) => _setActive(id, false);

  Future<AppUser> _setActive(int id, bool active) => _guard(() async {
    final res = await _dio.patch<dynamic>(
      '/employees/$id/${active ? 'activate' : 'deactivate'}',
    );
    return AppUser.fromJson(asJsonMap(unwrapData(res)));
  });

  @override
  Future<List<Department>> departments() => _guard(() async {
    final res = await _dio.get<dynamic>('/departments');
    return asJsonList(unwrapData(res)).map(Department.fromJson).toList();
  });

  @override
  Future<Department> createDepartment(String name) => _guard(() async {
    final res = await _dio.post<dynamic>('/departments', data: {'name': name});
    return Department.fromJson(asJsonMap(unwrapData(res)));
  });

  @override
  Future<Department> updateDepartment(int id, String name) => _guard(() async {
    final res = await _dio.put<dynamic>(
      '/departments/$id',
      data: {'name': name},
    );
    return Department.fromJson(asJsonMap(unwrapData(res)));
  });

  @override
  Future<CompanySettings> settings() => _guard(() async {
    final res = await _dio.get<dynamic>('/settings');
    return CompanySettings.fromJson(asJsonMap(unwrapData(res)));
  });

  @override
  Future<CompanySettings> updateSettings(CompanySettings settings) => _guard(
    () async {
      final res = await _dio.put<dynamic>('/settings', data: settings.toJson());
      final data = unwrapData(res);
      // Le serveur peut renvoyer les paramètres à jour ou un simple
      // message de confirmation : dans ce cas on garde les valeurs saisies.
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return CompanySettings.fromJson(data);
      }
      return settings;
    },
  );

  @override
  Future<List<AuditLogEntry>> auditLogs() => _guard(() async {
    final res = await _dio.get<dynamic>('/audit-logs');
    return asJsonList(unwrapData(res)).map(AuditLogEntry.fromJson).toList();
  });

  @override
  Future<DashboardToday> dashboardToday() => _guard(() async {
    final res = await _dio.get<dynamic>('/dashboard/today');
    return DashboardToday.fromJson(asJsonMap(unwrapData(res)));
  });
}

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/attendance.dart';

/// Résultat d'un envoi de présence au serveur.
sealed class SubmitResult {
  const SubmitResult();
}

class SubmitSynced extends SubmitResult {
  const SubmitSynced(this.record);
  final AttendanceRecord record;
}

/// 409 : une présence existe déjà ce jour-là (autre client_uuid).
class SubmitConflict extends SubmitResult {
  const SubmitConflict(this.message);
  final String message;
}

/// 422 : validation serveur (ex. hors périmètre revérifié côté Laravel).
class SubmitRejected extends SubmitResult {
  const SubmitRejected(this.message);
  final String message;
}

/// Pas de réseau / serveur injoignable : à garder dans la file locale.
class SubmitOffline extends SubmitResult {
  const SubmitOffline();
}

class HistoryResult {
  const HistoryResult({
    required this.records,
    required this.currentPage,
    required this.lastPage,
  });
  final List<AttendanceRecord> records;
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}

abstract class AttendanceRepository {
  Future<AttendanceRecord?> today();
  Future<CompanySettings> settings();
  Future<SubmitResult> submit(PendingAttendance pending);
  Future<HistoryResult> history({
    DateTime? from,
    DateTime? to,
    AttendanceStatus? status,
    int page = 1,
  });
}

/// Implémentation API (contrat docs/api.md, jeton Sanctum via ApiClient de Mindy).
class ApiAttendanceRepository implements AttendanceRepository {
  ApiAttendanceRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

  @override
  Future<AttendanceRecord?> today() async {
    final res = await _dio.get<dynamic>('/attendances/today');
    final data = (res.data as Map<String, dynamic>)['data'];
    if (data == null) return null;
    return AttendanceRecord.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CompanySettings> settings() async {
    final res = await _dio.get<dynamic>('/settings');
    final data = (res.data as Map<String, dynamic>)['data'];
    return CompanySettings.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<SubmitResult> submit(PendingAttendance pending) async {
    try {
      final res = await _dio.post<dynamic>(
        '/attendances',
        data: pending.toApiJson(),
      );
      final data = (res.data as Map<String, dynamic>)['data'];
      return SubmitSynced(
        AttendanceRecord.fromJson(data as Map<String, dynamic>),
      );
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      final message = _serverMessage(e);
      if (code == 409) return SubmitConflict(message);
      if (code == 422) return SubmitRejected(message);
      if (code != null && code < 500) return SubmitRejected(message);
      return const SubmitOffline();
    }
  }

  @override
  Future<HistoryResult> history({
    DateTime? from,
    DateTime? to,
    AttendanceStatus? status,
    int page = 1,
  }) async {
    final res = await _dio.get<dynamic>(
      '/attendances/history',
      queryParameters: {
        if (from != null) 'from': _date(from),
        if (to != null) 'to': _date(to),
        if (status != null) 'status': status.apiValue,
        'page': page,
      },
    );
    final body = res.data as Map<String, dynamic>;
    final list = (body['data'] as List<dynamic>? ?? const [])
        .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = body['meta'] as Map<String, dynamic>? ?? const {};
    return HistoryResult(
      records: list,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
    );
  }

  String _serverMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }
    return 'Le serveur a refusé l\'enregistrement.';
  }

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

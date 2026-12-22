import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_widgets.dart' show formatApiDate;
import '../../attendance/domain/attendance.dart';
import '../domain/report.dart';

/// Accès aux rapports de présence (Honoré, issue #15).
/// Contrat : docs/api.md — GET /reports, GET /reports/export,
/// GET /departments. Présence à l'arrivée uniquement.
abstract class ReportsRepository {
  /// GET /departments (filtre service)
  Future<List<Department>> departments();

  /// GET /reports?from=&to=&department_id=&status=
  Future<List<ReportRow>> report({
    required ReportRange range,
    int? departmentId,
    AttendanceStatus? status,
  });

  /// GET /reports/export?from=&to=&format=pdf|csv — fichier téléchargé
  /// en bytes. Les filtres service/statut actifs sont transmis en plus
  /// (le contrat ne les liste pas pour l'export ; Laravel les ignore
  /// s'ils ne sont pas gérés côté serveur).
  Future<ExportedReport> export({
    required ReportRange range,
    required ExportFormat format,
    int? departmentId,
    AttendanceStatus? status,
  });
}

class ApiReportsRepository implements ReportsRepository {
  ApiReportsRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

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
  Future<List<ReportRow>> report({
    required ReportRange range,
    int? departmentId,
    AttendanceStatus? status,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/reports',
        queryParameters: {
          'from': formatApiDate(range.from),
          'to': formatApiDate(range.to),
          'department_id': ?departmentId,
          if (status != null) 'status': status.apiValue,
        },
      );
      final rows = extractJsonList(
        unwrapData(res),
      ).map(ReportRow.fromJson).toList();
      rows.sort((a, b) {
        final byDate = (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0));
        return byDate != 0 ? byDate : a.employeeName.compareTo(b.employeeName);
      });
      return rows;
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<ExportedReport> export({
    required ReportRange range,
    required ExportFormat format,
    int? departmentId,
    AttendanceStatus? status,
  }) async {
    try {
      final res = await _dio.get<List<int>>(
        '/reports/export',
        queryParameters: {
          'from': formatApiDate(range.from),
          'to': formatApiDate(range.to),
          'format': format.apiValue,
          'department_id': ?departmentId,
          if (status != null) 'status': status.apiValue,
        },
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            'Accept': format == ExportFormat.pdf
                ? 'application/pdf'
                : 'text/csv',
          },
        ),
      );
      final bytes = res.data ?? const <int>[];
      if (bytes.isEmpty) {
        throw const ApiException(
          "L'export n'a renvoyé aucun fichier. Réessayez.",
        );
      }
      return ExportedReport(
        bytes: bytes,
        filename:
            _filenameFromHeaders(res.headers) ??
            'rapport-presence-${formatApiDate(range.from)}-'
                '${formatApiDate(range.to)}.${format.extension}',
        format: format,
      );
    } on DioException catch (e) {
      throw _exportError(e);
    } catch (e) {
      throw toApiException(e);
    }
  }

  String? _filenameFromHeaders(Headers headers) {
    final disposition = headers.value('content-disposition');
    if (disposition == null) return null;
    final match = RegExp(
      r'''filename\*?=(?:UTF-8'')?"?([^";]+)"?''',
    ).firstMatch(disposition);
    final name = match?.group(1)?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  /// En mode bytes, une erreur JSON du serveur arrive en octets :
  /// on tente d'en extraire le message français du contrat.
  ApiException _exportError(DioException e) {
    final data = e.response?.data;
    if (data is List<int> && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(data));
        if (decoded is Map<String, dynamic> && decoded['message'] is String) {
          return ApiException(
            decoded['message'] as String,
            statusCode: e.response?.statusCode,
          );
        }
      } catch (_) {
        // Corps non JSON : message générique ci-dessous.
      }
    }
    return toApiException(e);
  }
}

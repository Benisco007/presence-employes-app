import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_widgets.dart';
import '../domain/leave_request.dart';

/// Demandes (Honoré, issue #14) — contrat docs/api.md, section Demandes.
/// Le back-end de Fortuné n'est pas encore codé : on code contre le
/// contrat et on remonte des [ApiException] lisibles en français.
abstract class RequestsRepository {
  /// Mes propres demandes, filtrées par statut si précisé.
  Future<List<LeaveRequest>> myRequests({RequestStatus? status});

  /// Crée une demande (409 si chevauchement avec une demande existante).
  Future<LeaveRequest> create({
    required RequestType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  });

  /// Joint un justificatif (multipart, champ « file »).
  Future<LeaveRequest> uploadAttachment(int id, String filePath);

  /// Demandes de l'équipe (Responsable / RH et Directeur).
  Future<List<LeaveRequest>> teamRequests({RequestStatus? status});

  /// Approuve une demande (403 si c'est la sienne).
  Future<LeaveRequest> approve(int id);

  /// Refuse une demande ; le commentaire est obligatoire.
  Future<LeaveRequest> reject(int id, String comment);
}

class ApiRequestsRepository implements RequestsRepository {
  ApiRequestsRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

  @override
  Future<List<LeaveRequest>> myRequests({RequestStatus? status}) =>
      _list('/requests', status);

  @override
  Future<List<LeaveRequest>> teamRequests({RequestStatus? status}) =>
      _list('/requests/team', status);

  Future<List<LeaveRequest>> _list(String path, RequestStatus? status) async {
    try {
      final res = await _dio.get<dynamic>(
        path,
        queryParameters: {if (status != null) 'status': status.apiValue},
      );
      return asJsonList(unwrapData(res)).map(LeaveRequest.fromJson).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<LeaveRequest> create({
    required RequestType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/requests',
        data: {
          'type': type.apiValue,
          'start_date': formatApiDate(startDate),
          'end_date': formatApiDate(endDate),
          'reason': reason.trim(),
        },
      );
      return LeaveRequest.fromJson(asJsonMap(unwrapData(res)));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<LeaveRequest> uploadAttachment(int id, String filePath) async {
    final path = filePath.trim();
    if (!File(path).existsSync()) {
      throw const ApiException(
        "Le fichier du justificatif est introuvable sur cet appareil.",
      );
    }
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          path,
          filename: path.split(RegExp(r'[/\\]')).last,
        ),
      });
      final res = await _dio.post<dynamic>(
        '/requests/$id/attachment',
        data: formData,
      );
      return LeaveRequest.fromJson(asJsonMap(unwrapData(res)));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<LeaveRequest> approve(int id) async {
    try {
      final res = await _dio.post<dynamic>('/requests/$id/approve');
      return LeaveRequest.fromJson(asJsonMap(unwrapData(res)));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<LeaveRequest> reject(int id, String comment) async {
    try {
      final res = await _dio.post<dynamic>(
        '/requests/$id/reject',
        data: {'comment': comment.trim()},
      );
      return LeaveRequest.fromJson(asJsonMap(unwrapData(res)));
    } catch (e) {
      throw toApiException(e);
    }
  }
}

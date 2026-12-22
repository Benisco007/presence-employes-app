import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../domain/app_notification.dart';

/// Notifications (Mindy, issue #10, contrat docs/api.md).
abstract class NotificationsRepository {
  /// GET /notifications → liste de l'utilisateur connecté.
  Future<List<AppNotification>> fetch();

  /// POST /notifications/{id}/read.
  Future<void> markRead(int id);
}

/// Implémentation API via [ApiClient] (jeton Bearer ajouté automatiquement).
class ApiNotificationsRepository implements NotificationsRepository {
  ApiNotificationsRepository({ApiClient? client, Dio? dio})
    : _dio = dio ?? (client ?? ApiClient()).dio;

  final Dio _dio;

  @override
  Future<List<AppNotification>> fetch() async {
    try {
      final response = await _dio.get<dynamic>('/notifications');
      return asJsonList(
        unwrapData(response),
      ).map(AppNotification.fromJson).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<void> markRead(int id) async {
    try {
      await _dio.post<dynamic>('/notifications/$id/read');
    } catch (e) {
      throw toApiException(e);
    }
  }
}

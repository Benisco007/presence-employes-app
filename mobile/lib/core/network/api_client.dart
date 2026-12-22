import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../storage/secure_storage.dart';

/// Client HTTP de base vers l'API Laravel (Mindy, issue #9).
///
/// Ajoute automatiquement l'en-tête Authorization: Bearer jeton Sanctum
/// quand un jeton est stocké. Les réponses suivent le contrat docs/api.md :
/// succès { "data": ... }, erreur { "message": "...", "errors": {...} }.
class ApiClient {
  /// Appelé quand le serveur répond 401 (session expirée) hors login.
  /// Branché par SessionController pour nettoyer le jeton et revenir
  /// à l'écran de connexion.
  static void Function()? onUnauthorized;

  ApiClient({SecureStorage? secureStorage, Dio? dio})
    : _secureStorage = secureStorage ?? SecureStorage(),
      dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              headers: {'Accept': 'application/json'},
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _secureStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final path = error.requestOptions.path;
          if (error.response?.statusCode == 401 &&
              !path.contains('/auth/login')) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final SecureStorage _secureStorage;
}

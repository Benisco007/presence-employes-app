import 'package:dio/dio.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../domain/auth_session.dart';

/// Authentification et compte (Mindy, issue #10, contrat docs/api.md,
/// section Authentification). Les comptes sont créés par le Directeur :
/// aucune inscription libre dans l'application.
abstract class AuthRepository {
  /// POST /auth/login → jeton Sanctum + utilisateur.
  /// Erreurs : 422 identifiants refusés, 403 compte inactif.
  Future<AuthSession> login({required String email, required String password});

  /// POST /auth/logout, puis nettoyage de la session locale dans tous
  /// les cas, même si le serveur est injoignable.
  Future<void> logout();

  /// GET /auth/me → utilisateur connecté.
  Future<AppUser> me();

  /// PUT /auth/profile { "phone": "..." } → utilisateur à jour.
  Future<AppUser> updatePhone(String phone);

  /// POST /auth/change-password { current_password, new_password }.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// POST /auth/forgot-password { "email": "..." }.
  /// Endpoint absent du contrat actuel : si le serveur répond 404,
  /// l'erreur renvoyée invite à contacter le Directeur.
  Future<void> forgotPassword(String email);
}

/// Implémentation API via [ApiClient] (jeton Bearer ajouté automatiquement).
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({ApiClient? client, Dio? dio, SessionController? session})
    : _dio = dio ?? (client ?? ApiClient()).dio,
      _session = session ?? sessionController;

  final Dio _dio;
  final SessionController _session;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = asJsonMap(unwrapData(response));
      final token = data['token'] as String? ?? '';
      final userJson = asJsonMap(data['user']);
      if (token.isEmpty || userJson.isEmpty) {
        throw const ApiException(
          'Réponse du serveur incomplète. Réessayez dans un instant.',
        );
      }
      return AuthSession(token: token, user: AppUser.fromJson(userJson));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dio.post<dynamic>('/auth/logout');
    } catch (_) {
      // Serveur injoignable ou jeton déjà invalide : on nettoie quand
      // même la session locale, l'utilisateur doit pouvoir se déconnecter.
    } finally {
      await _session.clear();
    }
  }

  @override
  Future<AppUser> me() async {
    try {
      final response = await _dio.get<dynamic>('/auth/me');
      return AppUser.fromJson(asJsonMap(unwrapData(response)));
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<AppUser> updatePhone(String phone) async {
    try {
      final response = await _dio.put<dynamic>(
        '/auth/profile',
        data: {'phone': phone.trim()},
      );
      final data = asJsonMap(unwrapData(response));
      if (data.containsKey('id') || data.containsKey('email')) {
        return AppUser.fromJson(data);
      }
      // Le contrat ne précise pas le corps de réponse : si le serveur ne
      // renvoie pas l'utilisateur, on repart du profil en session.
      final current = _session.user;
      if (current != null) return current.copyWith(phone: phone.trim());
      throw const ApiException(
        'Réponse du serveur incomplète. Réessayez dans un instant.',
      );
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/auth/change-password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    } catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Future<void> forgotPassword(String email) async {
    try {
      await _dio.post<dynamic>(
        '/auth/forgot-password',
        data: {'email': email.trim()},
      );
    } catch (e) {
      final error = toApiException(e);
      if (error.statusCode == 404) {
        throw const ApiException(
          'Contactez le Directeur pour réinitialiser votre mot de passe.',
          statusCode: 404,
        );
      }
      throw error;
    }
  }
}

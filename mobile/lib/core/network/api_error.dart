import 'package:dio/dio.dart';

/// Erreur API lisible en français (contrat docs/api.md :
/// { "message": "...", "errors": { "champ": ["détail"] } }).
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.fieldErrors});

  final String message;
  final int? statusCode;
  final Map<String, List<String>>? fieldErrors;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isConflict => statusCode == 409;

  String? errorFor(String field) => fieldErrors?[field]?.firstOrNull;

  @override
  String toString() => message;
}

/// Convertit une erreur Dio en [ApiException] avec message français.
ApiException toApiException(Object error) {
  if (error is ApiException) return error;
  if (error is DioException) {
    final data = error.response?.data;
    final status = error.response?.statusCode;
    if (data is Map<String, dynamic>) {
      final errors = data['errors'];
      return ApiException(
        data['message'] as String? ?? _defaultMessage(status),
        statusCode: status,
        fieldErrors: errors is Map<String, dynamic>
            ? errors.map(
                (k, v) => MapEntry(
                  k,
                  (v as List<dynamic>? ?? const [])
                      .map((e) => e.toString())
                      .toList(),
                ),
              )
            : null,
      );
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        'Serveur injoignable. Vérifiez votre connexion puis réessayez.',
      );
    }
    return ApiException(_defaultMessage(status), statusCode: status);
  }
  return const ApiException('Une erreur inattendue est survenue. Réessayez.');
}

String _defaultMessage(int? status) => switch (status) {
  401 => 'Session expirée. Reconnectez-vous.',
  403 => "Vous n'avez pas l'autorisation pour cette action.",
  404 => 'Élément introuvable.',
  409 => 'Conflit : cette action est déjà enregistrée.',
  422 => 'Certaines informations sont invalides.',
  _ => 'Le serveur a renvoyé une erreur. Réessayez.',
};

/// Extrait le champ "data" d'une réponse du contrat.
dynamic unwrapData(Response<dynamic> response) {
  final data = response.data;
  if (data is Map<String, dynamic>) return data['data'];
  return data;
}

Map<String, dynamic> asJsonMap(dynamic value) =>
    value is Map<String, dynamic> ? value : <String, dynamic>{};

List<Map<String, dynamic>> asJsonList(dynamic value) =>
    value is List<dynamic>
    ? value.whereType<Map<String, dynamic>>().toList()
    : const [];

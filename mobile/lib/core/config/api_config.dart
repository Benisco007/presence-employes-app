/// Configuration de l'API Laravel (Mindy, issue #9).
///
/// Contrat : docs/api.md à la racine du dépôt (base /api/v1).
/// Sur émulateur Android, 10.0.2.2 pointe vers le PC de développement.
/// Sur téléphone réel, remplacer par l'IP du PC sur le réseau local,
/// par exemple : flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );
}

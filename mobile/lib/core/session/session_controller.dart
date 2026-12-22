import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../network/api_client.dart';
import '../network/api_error.dart';
import '../storage/secure_storage.dart';

/// Session de l'utilisateur connecté (Mindy, issue #9).
///
/// Le jeton Sanctum vit dans le stockage sécurisé ; au démarrage on
/// restaure la session via GET /auth/me. Un 401 nettoie le jeton et
/// renvoie vers la connexion (garde dans le routeur).
class SessionController extends ChangeNotifier {
  SessionController({ApiClient? client, SecureStorage? storage})
    : _client = client ?? ApiClient(),
      _storage = storage ?? SecureStorage() {
    ApiClient.onUnauthorized = () {
      if (_user != null) clear();
    };
  }

  final ApiClient _client;
  final SecureStorage _storage;

  AppUser? _user;
  bool _restoring = true;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get restoring => _restoring;

  /// À appeler au démarrage : vrai si une session valide existe.
  Future<bool> restore() async {
    try {
      final token = await _storage.readToken();
      if (token == null || token.isEmpty) {
        _user = null;
        return false;
      }
      final response = await _client.dio.get<dynamic>('/auth/me');
      _user = AppUser.fromJson(asJsonMap(unwrapData(response)));
      return true;
    } catch (e) {
      final error = toApiException(e);
      if (error.isUnauthorized) {
        await _storage.clearToken();
        _user = null;
      }
      // Hors ligne au démarrage : on garde le jeton, l'utilisateur
      // réessaiera ; pas de session affichée sans profil confirmé.
      return _user != null;
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  Future<void> setSession(String token, AppUser user) async {
    await _storage.saveToken(token);
    _user = user;
    _restoring = false;
    notifyListeners();
  }

  void updateUser(AppUser user) {
    _user = user;
    notifyListeners();
  }

  Future<void> clear() async {
    await _storage.clearToken();
    _user = null;
    notifyListeners();
  }
}

/// Instance partagée par le routeur et les écrans.
final sessionController = SessionController();

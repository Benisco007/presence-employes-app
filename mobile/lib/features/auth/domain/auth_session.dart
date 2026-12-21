import '../../../core/models/app_user.dart';

/// Résultat d'une connexion réussie (contrat docs/api.md :
/// POST /auth/login → { "data": { "token": "...", "user": { ... } } }).
class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AppUser user;
}

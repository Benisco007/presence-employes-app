import 'package:go_router/go_router.dart';

import 'role_shell.dart';

/// Navigation (Mindy, issue #9).
///
/// Une seule route racine : [RootPage] restaure la session, affiche la
/// connexion si aucun jeton valide, sinon la coquille adaptée au rôle.
/// Les écrans internes (marquage, formulaires, détails) sont poussés
/// en Navigator classique depuis leurs pages parentes.
final appRouter = GoRouter(
  initialLocation: '/',
  routes: [GoRoute(path: '/', builder: (context, state) => const RootPage())],
);

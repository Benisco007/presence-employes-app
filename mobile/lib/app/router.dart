import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Navigation de base (Mindy, issue #9).
///
/// Chaque fonctionnalité ajoute ses routes ici via Mindy (fichier commun),
/// les écrans eux-mêmes vivent dans lib/features/module/presentation/.
final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const _HomePlaceholder()),
  ],
);

class _HomePlaceholder extends StatelessWidget {
  const _HomePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Présence des employés')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Socle Flutter prêt.\n'
            'Connexion : Mindy (#10) · Présence : Marie-Josée (#11)\n'
            'Demandes / RH / Directeur : Honoré (#14-#16)',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

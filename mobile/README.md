# Mobile — Application Flutter (Présence des employés)

Équipe front-end : Mindy, Marie-Josée, Honoré. Branche : `front-end`
(travail uniquement dans `mobile/`). Contrat d'API : `docs/api.md` à la
racine du dépôt. Tâches : issues GitHub #9 à #16.

Présence à l'arrivée uniquement, par empreinte digitale Android +
géolocalisation dans le périmètre de l'entreprise, avec mode hors
ligne synchronisé automatiquement. Rôles : Employé, Responsable / RH,
Directeur.

## Démarrage

```bash
cd mobile
flutter pub get
flutter run
```

> Note : `android/gradle/wrapper/gradle-wrapper.jar` (binaire) n'est pas
> dans le dépôt. Si Gradle le réclame, régénérez les fichiers Android
> manquants une fois avec `flutter create --platforms=android .`
> (vos fichiers lib/ et pubspec.yaml ne sont pas écrasés), puis relancez.

Par défaut, l'API est cherchée sur `http://10.0.2.2:8000/api/v1`
(émulateur Android vers le PC). Sur téléphone réel, le PC et le
téléphone doivent être sur le même réseau Wi-Fi, le back-end lancé avec
`php artisan serve --host=0.0.0.0 --port=8000`, puis :

```bash
flutter run --dart-define=API_BASE_URL=http://IP_DU_PC:8000/api/v1
```

## Comptes de démonstration (seedés côté back-end)

Mot de passe commun : `password`

- Directeur : `directeur@entreprise.example`
- Responsable / RH : `rh@entreprise.example`
- Employé : `employe@entreprise.example`

## Structure

- `lib/app/` : application, routeur et coquille de navigation par rôle.
- `lib/core/` : config API, client réseau (jeton Sanctum, 401 →
  retour connexion), session, stockage sécurisé, thème, widgets
  communs ; services empreinte/GPS/connectivité/sync et base locale.
- `lib/features/<module>/` : data / domain / presentation par
  fonctionnalité (auth, attendance, history, requests, dashboard,
  reports, director, profile, notifications).

## Tests

```bash
flutter analyze
flutter test
```

## Règles

- Chacun travaille dans ses fichiers ; `pubspec.yaml`, le routeur, le
  thème et `AndroidManifest.xml` sont les fichiers communs.
- Ne jamais committer `build/`, `.dart_tool/` ni les fichiers
  générés lourds.

# Mobile — Application Flutter (Présence des employés)

Équipe : Mindy, Marie-Josée, Honoré. Branche : `front-end` (travail uniquement dans `mobile/`).
Contrat d'API : `docs/api.md` à la racine du dépôt. Tâches : issues GitHub #9 à #16.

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

Par défaut, l'API est cherchée sur `http://10.0.2.2:8000/api/v1` (émulateur
Android vers le PC). Sur téléphone réel :

```bash
flutter run --dart-define=API_BASE_URL=http://IP_DU_PC:8000/api/v1
```

## Structure

- `lib/app/` : application et navigation (Mindy).
- `lib/core/` : config API, client réseau, stockage sécurisé, thème,
  widgets communs (Mindy) ; services empreinte/GPS/connectivité/sync
  et base locale (Marie-Josée).
- `lib/features/<module>/` : data / domain / presentation par fonctionnalité.

## Règles

- `pubspec.yaml`, le routeur, le thème et `AndroidManifest.xml` sont
  réservés à Mindy : demander l'ajout de dépendances/permissions.
- Ne jamais committer `build/`, `.dart_tool/` ni les fichiers générés lourds.

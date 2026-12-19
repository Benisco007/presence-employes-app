# Architecture — Présence des employés

## Vue d'ensemble

```text
Application Flutter (Android)
  - empreinte digitale vérifiée localement par Android
  - position GPS et précision
  - file locale des présences en attente de synchronisation
        │  HTTPS, JSON, jeton Sanctum
        ▼
API Laravel (routes /api/v1)
  - authentification et rôles
  - revérification du périmètre GPS et de l'unicité du jour
  - demandes, tableau de bord, rapports, audit
        │
        ▼
MySQL
```

Flutter n'est jamais la seule autorité : Laravel revérifie chaque présence reçue (rôle, date, périmètre, unicité) avant de l'accepter définitivement.

## Flux de marquage de présence

1. Flutter récupère la position GPS et sa précision.
2. Flutter vérifie localement que l'employé est dans le périmètre autorisé.
3. Android demande l'empreinte digitale ; l'application reçoit seulement succès ou échec.
4. Flutter crée l'enregistrement avec un `client_uuid` unique et l'heure de capture.
5. En ligne : envoi immédiat. Hors ligne : stockage local, état « Présence enregistrée sur le téléphone — en attente de synchronisation », envoi automatique au retour du réseau.
6. Laravel revérifie le périmètre, le rôle, la date et l'unicité, conserve séparément l'heure de capture et l'heure de réception, puis confirme ou marque « à vérifier ».

Conditions préalables : première connexion en ligne obligatoire pour récupérer le compte, l'heure d'arrivée prévue, la tolérance et le périmètre, conservés localement.

## Tables MySQL principales

```text
departments
users
company_settings
attendances
leave_requests
notifications
audit_logs
personal_access_tokens
```

`attendances` contient notamment : `client_uuid` (unique), `user_id`, `attendance_date`, `captured_at`, `received_at`, `latitude`, `longitude`, `gps_accuracy`, `biometric_verified`, `is_mock_location`, `status` (`present`, `late`, `absent`, `leave`, `to_verify`), `sync_status`. Contrainte unique sur `user_id + attendance_date`. Aucune empreinte n'est stockée, seulement `biometric_verified`.

Rôles en base : `employee`, `manager`, `director`. Affichage Flutter : « Employé », « Responsable / RH », « Directeur ».

## Responsabilités par couche

Backend Laravel :

- Controllers : recevoir la demande, renvoyer la réponse.
- Form Requests : valider les données.
- Services : règles métier (présence, périmètre GPS, rapports, audit).
- Policies : droits selon le rôle.
- Resources : format exact des réponses JSON.

Mobile Flutter, organisation par fonctionnalité (`auth`, `attendance`, `history`, `requests`, `dashboard`, `reports`, `director`, `profile`) :

- `presentation` : écrans et boutons.
- `controller` : état de l'écran et actions de l'utilisateur.
- `repository` : données depuis l'API ou le stockage local.
- `api` : appels HTTP vers Laravel.
- `core/services` : empreinte digitale, GPS, connectivité, synchronisation.

Packages Flutter envisagés : `dio`, `flutter_riverpod`, `go_router`, `local_auth`, `geolocator`, `connectivity_plus`, `drift`, `flutter_secure_storage`.

## Propriété des fichiers

Chaque fichier a un seul propriétaire, indiqué dans les issues GitHub #1 à #16. Fichiers communs back-end (`routes/api.php`, `composer.json`, `composer.lock`, `DatabaseSeeder.php`, `.env.example`) : Béni uniquement ; `routes/api.php` ne fait qu'importer le fichier de routes de chacun. Fichiers communs front-end (`pubspec.yaml`, routeur, thème, `AndroidManifest.xml`) : Mindy uniquement.

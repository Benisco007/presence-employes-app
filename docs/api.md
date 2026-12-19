# Contrat d'API — Présence des employés

Version 1. Ce contrat est figé avant le développement des écrans : le front-end Flutter et le back-end Laravel codent tous les deux contre ce document. Toute modification passe par Béni (issue #1) et est annoncée au groupe avant d'être appliquée.

## Conventions

- Base : `/api/v1`, réponses en JSON, dates et heures en ISO 8601 avec fuseau (ex. `2026-12-19T07:58:00+01:00`).
- Authentification : jeton Laravel Sanctum, en-tête `Authorization: Bearer <jeton>`, sauf pour la connexion.
- Rôles : `employee` (Employé), `manager` (Responsable / RH), `director` (Directeur).
- Succès : `{ "data": { ... } }` ou `{ "data": [ ... ] }`. Listes paginées : ajouter `"meta": { "current_page": 1, "last_page": 1, "total": 0 }`.
- Erreur : `{ "message": "Texte lisible en français", "errors": { "champ": ["détail"] } }` (`errors` seulement pour les erreurs de validation, code 422).
- Codes : 200 succès, 201 création, 401 non connecté, 403 rôle non autorisé, 404 introuvable, 409 conflit (ex. présence déjà enregistrée), 422 validation.

## Objets principaux

Utilisateur :

```json
{
  "id": 1,
  "name": "Nom Prénom",
  "email": "employe@entreprise.example",
  "phone": "+22900000000",
  "matricule": "EMP-001",
  "role": "employee",
  "department": { "id": 1, "name": "Comptabilité" },
  "is_active": true
}
```

Présence :

```json
{
  "id": 10,
  "client_uuid": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d",
  "user_id": 1,
  "attendance_date": "2026-12-19",
  "captured_at": "2026-12-19T07:58:00+01:00",
  "received_at": "2026-12-19T07:58:04+01:00",
  "latitude": 6.3703,
  "longitude": 2.3912,
  "gps_accuracy": 12.5,
  "biometric_verified": true,
  "is_mock_location": false,
  "status": "present",
  "sync_status": "synced"
}
```

`status` : `present`, `late`, `absent`, `leave`, `to_verify`. `sync_status` : `synced` côté serveur ; `pending` n'existe que localement dans Flutter.

Paramètres de l'entreprise :

```json
{
  "expected_arrival_time": "08:00",
  "late_tolerance_minutes": 10,
  "working_days": [1, 2, 3, 4, 5],
  "company_latitude": 6.3703,
  "company_longitude": 2.3912,
  "allowed_radius_meters": 100
}
```

Demande (congé, absence, justification) :

```json
{
  "id": 5,
  "user_id": 1,
  "type": "leave",
  "start_date": "2026-12-24",
  "end_date": "2026-12-26",
  "reason": "Congé familial",
  "attachment_url": null,
  "status": "pending",
  "review_comment": null,
  "reviewed_by": null,
  "reviewed_at": null
}
```

`type` : `leave`, `absence`, `justification`. `status` : `pending`, `approved`, `rejected`. Le commentaire est obligatoire en cas de refus.

## Authentification (Béni ↔ Mindy)

```text
POST /api/v1/auth/login     { "email": "...", "password": "..." }
  → 200 { "data": { "token": "...", "user": { ... } } }
POST /api/v1/auth/logout    → 200
GET  /api/v1/auth/me        → 200 { "data": { utilisateur } }
PUT  /api/v1/auth/profile   { "phone": "..." }  (coordonnées modifiables uniquement)
POST /api/v1/auth/change-password  { "current_password": "...", "new_password": "..." }
```

## Paramètres (Béni ↔ Mindy / Honoré)

```text
GET /api/v1/settings        → 200 { "data": { paramètres } }   (tous les rôles connectés)
PUT /api/v1/settings        (Directeur uniquement)
```

Flutter conserve les paramètres localement après la première connexion en ligne, pour le marquage hors ligne.

## Présence (Béni ↔ Marie-Josée)

```text
POST /api/v1/attendances
{
  "client_uuid": "uuid généré par Flutter",
  "captured_at": "2026-12-19T07:58:00+01:00",
  "latitude": 6.3703,
  "longitude": 2.3912,
  "gps_accuracy": 12.5,
  "biometric_verified": true,
  "is_mock_location": false
}
→ 201 { "data": { présence } }
```

Règles côté serveur :

- `biometric_verified` doit être `true`, sinon 422. Aucune donnée biométrique n'est envoyée.
- Laravel revérifie le périmètre GPS : hors périmètre → 422 avec message explicite.
- Une seule présence par employé et par jour : second envoi avec un autre `client_uuid` → 409.
- Idempotence : renvoyer le même `client_uuid` (synchronisation répétée) renvoie 200 avec la présence déjà enregistrée, sans doublon.
- `captured_at` est l'heure du marquage sur le téléphone, `received_at` l'heure de réception serveur. Le statut (`present` / `late`) est calculé à partir de `captured_at`, de l'heure d'arrivée prévue et de la tolérance. En cas d'incohérence (heure invraisemblable, précision GPS insuffisante, position simulée), la présence est enregistrée avec `status: "to_verify"`.

```text
GET /api/v1/attendances/today     → 200 { "data": { présence } } ou { "data": null }
GET /api/v1/attendances/history?from=2026-12-01&to=2026-12-31&status=late
                                  → 200 liste paginée (historique personnel)
```

## Demandes (Fortuné ↔ Honoré)

```text
GET  /api/v1/requests?status=pending        (ses propres demandes)
POST /api/v1/requests                       { "type": "...", "start_date": "...", "end_date": "...", "reason": "..." }
POST /api/v1/requests/{id}/attachment       (justificatif, multipart, champ "file")
GET  /api/v1/requests/team?status=pending   (Responsable / RH et Directeur)
POST /api/v1/requests/{id}/approve          (Responsable / RH et Directeur)
POST /api/v1/requests/{id}/reject           { "comment": "obligatoire" }
```

Règles : pas de chevauchement avec une demande existante du même employé (409) ; on ne valide pas sa propre demande (403).

## Tableau de bord, historique d'équipe, rapports (Emma ↔ Honoré)

```text
GET /api/v1/dashboard/today
  → 200 { "data": { "present": 0, "late": 0, "absent": 0, "on_leave": 0, "to_verify": 0 } }
GET /api/v1/employees/{id}/attendances?from=...&to=...   (Responsable / RH et Directeur)
GET /api/v1/reports?from=...&to=...&department_id=...&status=...
GET /api/v1/reports/export?from=...&to=...&format=pdf|csv
POST /api/v1/attendances/{id}/correct       { "status": "present", "reason": "obligatoire" }
GET /api/v1/audit-logs                      (Directeur ; Responsable / RH en lecture)
```

Toute correction est tracée dans le journal d'audit : qui, quand, ancienne valeur, nouvelle valeur, motif. Une correction n'est pas une méthode de marquage de remplacement.

## Employés et services (Fortuné ↔ Honoré, Directeur)

```text
GET   /api/v1/employees?search=...&department_id=...&role=...
POST  /api/v1/employees            { "name": "...", "email": "...", "phone": "...", "role": "employee", "department_id": 1, "password": "..." }
PUT   /api/v1/employees/{id}
PATCH /api/v1/employees/{id}/deactivate
PATCH /api/v1/employees/{id}/activate
GET   /api/v1/departments
POST  /api/v1/departments          { "name": "..." }
PUT   /api/v1/departments/{id}
```

Création, modification et désactivation : Directeur uniquement. Le matricule est généré par le serveur.

## Notifications

```text
GET  /api/v1/notifications
POST /api/v1/notifications/{id}/read
```

Objet : `{ "id": 1, "type": "request_approved", "title": "...", "body": "...", "read_at": null, "created_at": "..." }`.

## À confirmer ensemble avant de coder

- Valeurs par défaut des paramètres (heure d'arrivée, tolérance, rayon) pour la démonstration.
- Format d'export retenu en priorité : PDF ou CSV/Excel.
- Données de démonstration pour la soutenance (employés fictifs des trois rôles).

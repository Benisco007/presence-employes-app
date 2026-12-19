# Application mobile de présence des employés

Application mobile permettant de marquer la présence des employés d'une entreprise, à l'arrivée uniquement.

Projet de classe réalisé en groupe.

## Principe retenu

- L'employé marque sa présence depuis son téléphone Android.
- Le marquage exige **deux conditions cumulatives** :
  1. l'empreinte digitale vérifiée localement par Android ;
  2. la géolocalisation dans le périmètre autorisé de l'entreprise.
- Aucune donnée biométrique n'est transmise ni stockée : l'application reçoit seulement le succès ou l'échec de la vérification locale.
- Hors ligne, la présence est enregistrée sur le téléphone avec l'heure de capture, les coordonnées et la précision GPS, puis synchronisée automatiquement au retour de la connexion.
- Une seule présence par employé et par jour.

## Acteurs

| Acteur | Rôle dans l'application |
|---|---|
| Employé | Marquer sa présence à l'arrivée, consulter son historique, déposer une demande de congé, d'absence ou de justification |
| Responsable / RH | Suivre les présences, valider ou refuser les demandes, corriger un enregistrement avec motif, consulter les rapports |
| Directeur | Gérer les employés et les services, configurer l'heure d'arrivée, la tolérance et le périmètre GPS, consulter le journal d'audit |

Les comptes sont créés par le Directeur. Il n'y a pas d'inscription libre.

## Technologies

- **Mobile :** Flutter (Android en priorité)
- **Backend :** PHP + Laravel, API REST
- **Base de données :** MySQL
- **Authentification API :** Laravel Sanctum

## Organisation du dépôt

```text
presence-employes-app/
├── mobile/       # Application Flutter
├── backend/      # API Laravel
├── docs/
│   ├── api.md
│   └── architecture.md
├── .gitignore
└── README.md
```

## Branches et équipes

| Branche | Contenu | Équipe |
|---|---|---|
| `main` | Version stable et intégrée | Béni (intégration) |
| `front-end` | `mobile/` uniquement | Mindy, Marie-Josée, Honoré |
| `back-end` | `backend/` uniquement | Béni, Fortuné, Emma |

Règles de travail :

- Personne ne pousse directement sur `main`.
- L'équipe front-end ne modifie que `mobile/`, l'équipe back-end ne modifie que `backend/`.
- Chaque fichier a un seul propriétaire, indiqué dans l'issue GitHub correspondante. Pour modifier le fichier d'un autre membre, on demande à son propriétaire.
- Les branches de travail personnelles sont nommées par exemple `back-end/beni-auth` ou `front-end/marie-presence`, puis fusionnées dans `back-end` ou `front-end`.
- Le contrat d'API est figé dans [`docs/api.md`](docs/api.md) avant le développement des écrans. Toute modification du contrat passe par Béni et est annoncée au groupe.
- `git pull` avant de commencer et avant de pousser. Commits petits, une tâche à la fois, messages en français simple.

## Tâches

Les tâches sont suivies dans les issues GitHub du dépôt (#1 à #16), avec pour chacune la checklist, les fichiers exclusifs et les critères de fin.

Ordre de démarrage :

1. Contrat d'API, README et `.gitignore` sur `main` (issue #1).
2. Authentification complète Flutter ↔ Laravel.
3. Marquage de présence en ligne, puis hors ligne.
4. Employés, services et demandes.
5. Tableau de bord, rapports et audit.
6. Tests avec les trois rôles, fusion dans `main`, test final.

## Groupe de projet

| Membre | Équipe |
|---|---|
| Béni | Back-end (intégration) |
| Fortuné | Back-end |
| Emma | Back-end |
| Mindy | Front-end (intégration) |
| Marie-Josée | Front-end |
| Honoré | Front-end |

- Établissement : _à compléter_
- Classe / filière : _à compléter_
- Enseignant encadrant : _à compléter_
- Date de remise : _à compléter_

## État du projet

- [x] Cahier des charges rédigé et harmonisé avec les décisions du groupe
- [x] Dépôt GitHub privé créé, branches `main`, `front-end` et `back-end`
- [x] Tâches réparties en 16 issues GitHub
- [ ] Contrat d'API validé sur `main`
- [ ] Développement back-end et front-end
- [ ] Tests d'acceptation
- [ ] Soutenance

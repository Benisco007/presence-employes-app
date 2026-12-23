# Application mobile de présence des employés

Application mobile Android permettant de marquer la présence des employés d'une entreprise **à l'arrivée uniquement**, par **empreinte digitale vérifiée localement par Android** et **géolocalisation dans le périmètre autorisé** de l'entreprise.

Projet de classe réalisé en groupe à l'**Université d'Abomey-Calavi (UAC)**, **École Nationale d'Économie Appliquée et de Management (ENEAM)**, sous la supervision du **Dr Wahabou TABA CHABI K.**, année académique **2026-2027**.

## Rapport du projet

Le rapport final du projet se trouve à deux endroits du dépôt, pour être retrouvé facilement :

- à la racine : [`Rapport_de_projet_Application_mobile_presence_employes.docx`](Rapport_de_projet_Application_mobile_presence_employes.docx)
- dans le dossier `docs` : [`docs/Rapport_de_projet_Application_mobile_presence_employes.docx`](docs/Rapport_de_projet_Application_mobile_presence_employes.docx)

Les deux fichiers sont identiques. Le dossier de documentation s'appelle bien **`docs`** (et non « document »). Il contient aussi le contrat d'API ([`docs/api.md`](docs/api.md)) et l'architecture ([`docs/architecture.md`](docs/architecture.md)).

## APK Android

L'APK Android compilé de l'application se trouve dans les **Releases** du dépôt GitHub, à l'adresse suivante :

- **Release :** [apk-v1.0.1](https://github.com/Benisco007/presence-employes-app/releases/tag/apk-v1.0.1)
- **Fichier à télécharger :** `presence-employes.apk`

L'APK a été compilé automatiquement par GitHub Actions à partir de la branche `main`, avec le workflow [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml). L'adresse de l'API gravée dans cet APK est `http://192.168.0.106:8000/api/v1` : pour l'utiliser, le serveur Laravel doit être lancé sur le PC correspondant et le téléphone doit être sur le même réseau Wi-Fi. Si l'adresse IP du PC change, relancer le workflow « Compiler l'APK Android » dans l'onglet **Actions** du dépôt en indiquant la nouvelle adresse, puis télécharger l'APK de la nouvelle release.

## Principe retenu

- L'employé marque sa présence depuis son téléphone Android, à l'arrivée uniquement. Il n'y a ni pointage de départ, ni calcul des heures travaillées.
- Le marquage exige **deux conditions cumulatives** :
  1. l'empreinte digitale vérifiée localement par Android ;
  2. la géolocalisation dans le périmètre autorisé de l'entreprise.
- Aucune donnée biométrique n'est transmise ni stockée : l'application reçoit seulement le succès ou l'échec de la vérification locale.
- Hors ligne, la présence est enregistrée sur le téléphone avec l'heure de capture, les coordonnées et la précision GPS, puis synchronisée automatiquement au retour de la connexion, sans doublon.
- Une seule présence par employé et par jour. Une fois la présence marquée ou en attente de synchronisation, le bouton devient non cliquable.
- Le serveur revérifie le périmètre, l'unicité du jour et la cohérence de l'heure ; une présence douteuse est marquée « à vérifier ».

## Acteurs

| Acteur | Rôle dans l'application |
|---|---|
| Employé | Marquer sa présence à l'arrivée, consulter son historique, déposer une demande de congé, d'absence ou de justification avec justificatif éventuel |
| Responsable / RH | Marquer sa présence, suivre les présences de l'équipe, valider ou refuser les demandes, corriger un enregistrement avec motif, consulter et exporter les rapports en CSV |
| Directeur / Administrateur | Assurer la direction et l'administration métier : gérer les comptes, les rôles et les services, configurer l'heure d'arrivée, la tolérance, les jours travaillés et le périmètre GPS, valider les demandes, consulter les rapports et le journal d'audit |

Les comptes sont créés par le Directeur / Administrateur. Il n'y a pas d'inscription libre. En cas de mot de passe oublié, l'utilisateur contacte le Directeur / Administrateur.

## Fonctionnalités réalisées

- Connexion sécurisée par e-mail et mot de passe, session restaurée, navigation adaptée au rôle, notifications dans l'application.
- Profil : consultation, modification du téléphone, changement de mot de passe.
- Marquage de présence : état du jour, contrôle GPS et du périmètre, empreinte digitale, confirmation avec statut « à l'heure » ou « en retard », messages explicites en cas d'échec.
- Hors ligne : file locale des présences en attente et synchronisation automatique idempotente.
- Historique personnel filtrable.
- Demandes de congé, d'absence et de justification, avec justificatif facultatif PDF, JPG ou PNG de 5 Mo maximum, suivi de l'état, validation ou refus avec commentaire obligatoire en cas de refus, interdiction de valider sa propre demande.
- Tableau de bord du jour : présents, absents, retardataires, employés en congé, présences à vérifier ; recherche et filtres par service et statut ; fiche employé avec historique.
- Correction d'une présence avec motif obligatoire, tracée dans le journal d'audit.
- Rapports filtrés par période, service et statut, avec taux de présence et de ponctualité, export **CSV**. L'export PDF n'est pas encore disponible.
- Espace Directeur / Administrateur : gestion des employés et des services, activation et désactivation des comptes, paramètres de l'entreprise.

## Technologies

- **Mobile :** Flutter (Android en priorité)
- **Backend :** PHP + Laravel, API REST
- **Base de données :** MySQL
- **Authentification API :** Laravel Sanctum
- **Stockage local mobile :** base SQLite pour la file des présences en attente de synchronisation

## Organisation du dépôt

```text
presence-employes-app/
├── mobile/       # Application Flutter
├── backend/      # API Laravel
├── docs/
│   ├── api.md
│   ├── architecture.md
│   └── Rapport_de_projet_Application_mobile_presence_employes.docx
├── Rapport_de_projet_Application_mobile_presence_employes.docx
├── .gitignore
└── README.md
```

## Évolution du projet

Le projet a été mené en groupe de six, avec une répartition par fichiers exclusifs pour limiter les conflits, et un suivi par issues GitHub (#1 à #16).

1. **Cadrage et cahier des charges.** Le groupe a d'abord rédigé un cahier des charges complet, puis l'a harmonisé avec les décisions finales : marquage à l'arrivée uniquement, empreinte digitale Android + géolocalisation comme seul mode de contrôle, suppression du code QR, de la photo et des autres recours, trois acteurs (Employé, Responsable / RH, Directeur / Administrateur), pointage hors ligne avec synchronisation différée.
2. **Mise en place du dépôt.** Dépôt GitHub créé avec trois branches principales : `main` pour la version intégrée, `front-end` pour `mobile/` et `back-end` pour `backend/`. Le contrat d'API, le README et la documentation d'architecture ont été posés sur `main`, ainsi que les socles Laravel et Flutter sur leurs branches respectives.
3. **Développement back-end.** Authentification Sanctum, rôles, paramètres de l'entreprise, marquage de présence et synchronisation hors ligne côté serveur, employés, services, demandes et justificatifs, historique, tableau de bord, rapports et export CSV, correction de présence et journal d'audit.
4. **Développement front-end.** Socle Flutter et navigation par rôle, connexion, profil et notifications, marquage de présence avec GPS et empreinte, file hors ligne et synchronisation, historique, demandes, tableau de bord, rapports, espace Directeur / Administrateur, gestion des employés, des services et des paramètres. Les parties de membres momentanément indisponibles ont été reprises par le groupe pour tenir l'échéance.
5. **Intégration.** Les branches des membres ont été fusionnées dans `back-end`, puis `back-end` et `front-end` ont été fusionnées dans `main`. Une correction a remplacé un middleware incompatible par une vraie classe Laravel afin de faire passer les migrations et les tests.
6. **Tests.** Tests automatisés exécutés : **72 tests Laravel au vert** côté serveur et **114 tests Flutter au vert** côté mobile. L'application a ensuite été compilée et testée sur un téléphone Android réel, connectée au serveur Laravel local : connexion des trois rôles, page de présence, contrôle GPS du périmètre et empreinte digitale.
7. **Corrections de terrain.** Les tests sur téléphone ont conduit à plusieurs corrections : autorisation des connexions HTTP locales pour la démonstration, affichage immédiat de la page Présence avec données en arrière-plan, relecture des paramètres du serveur avant chaque marquage, précision GPS acceptée jusqu'à 100 m avec statut « à vérifier » au-delà de 50 m, filtres lisibles, débordements d'interface corrigés, bouton de présence non cliquable après marquage, sélecteur de justificatif.
8. **Rapport.** Le rapport final, avec page de garde UAC / ENEAM, diagrammes UML, architecture, fonctionnement, réalisation, tests et limites, a été déposé dans le dépôt : à la racine et dans `docs/`.
9. **APK.** Un workflow GitHub Actions compile l'APK Android release à partir de `main` et le publie dans les Releases du dépôt : la release `apk-v1.0.1` contient le fichier `presence-employes.apk` téléchargeable.

## Installation et lancement

### Serveur Laravel

Prérequis : PHP, Composer, MySQL (Laragon ou XAMPP selon le poste).

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```

La base MySQL à créer s'appelle `presence_employes`. Vérification : ouvrir `http://127.0.0.1:8000/api/v1/health`, la réponse doit indiquer `"status":"ok"`. Pour consulter les justificatifs par lien, lancer une fois `php artisan storage:link`.

### Application Flutter

Prérequis : Flutter, un téléphone Android avec débogage USB ou un émulateur.

```bash
cd mobile
flutter pub get
flutter devices
flutter run --dart-define=API_BASE_URL=http://ADRESSE_IP_DU_PC:8000/api/v1
```

Pendant la démonstration locale, le téléphone et le PC doivent être sur le même réseau Wi-Fi, et l'adresse IP du PC sur ce réseau doit être vérifiée avant le lancement. Sur Windows, si le chemin du projet contient un accent, compiler depuis une copie dans un chemin sans accent, avec les caches Flutter et Gradle sur le même lecteur.

Comptes de démonstration créés par le seeder, mot de passe `password` :

| Rôle | E-mail |
|---|---|
| Directeur / Administrateur | `directeur@entreprise.example` |
| Responsable / RH | `rh@entreprise.example` |
| Employé | `employe@entreprise.example` |

Avant de tester le marquage, se connecter en Directeur / Administrateur et régler le périmètre GPS sur le lieu réel de test.

## Groupe de projet

| Membre | Équipe |
|---|---|
| HOUNTONDJI Béni | Back-end (intégration) |
| ADEMOLA Fortuné | Back-end |
| GBO Anianou Vignon | Back-end |
| DJIDOHOKPIN Oluwatobi | Front-end (intégration) |
| SINDEDJI Marie-Josée | Front-end |
| KAKPO Honoré | Front-end |

- Établissement : Université d'Abomey-Calavi (UAC) — École Nationale d'Économie Appliquée et de Management (ENEAM)
- Enseignant encadrant : Dr Wahabou TABA CHABI K.
- Année académique : 2026-2027

## Limites connues et perspectives

- Export PDF pas encore disponible : seul l'export CSV fonctionne.
- Mot de passe oublié traité par le Directeur / Administrateur, sans réinitialisation automatique.
- Jours fériés non gérés séparément ; seuls les jours travaillés définis dans les paramètres sont pris en compte.
- Démonstration en serveur local HTTP sur le réseau Wi-Fi ; en production, l'API doit être hébergée et servie en HTTPS.
- Une seule entreprise, un seul site, un seul horaire dans cette première version.
- Perspectives : export PDF, jours fériés, interface web, version iOS, plusieurs sites, horaires par service, hébergement de production, lien avec la paie.

## État du projet

- [x] Cahier des charges rédigé et harmonisé avec les décisions du groupe
- [x] Dépôt GitHub créé, branches `main`, `front-end` et `back-end`
- [x] Tâches réparties en 16 issues GitHub
- [x] Contrat d'API posé sur `main`
- [x] Développement back-end et front-end
- [x] Intégration dans `main`
- [x] Tests automatisés : 72 tests Laravel et 114 tests Flutter au vert
- [x] Application compilée et testée sur téléphone Android réel
- [x] Rapport final déposé dans le dépôt, à la racine et dans `docs/`
- [x] APK Android compilé par GitHub Actions et publié en release (`apk-v1.0.1`, fichier `presence-employes.apk`)

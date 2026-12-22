# Backend — API Laravel (Présence des employés)

Équipe : Béni, Fortuné, Emma. Branche : `back-end` (travail uniquement dans `backend/`).
Contrat d'API : `docs/api.md` à la racine du dépôt. Tâches : issues GitHub #2 à #8.

## Démarrage avec Laragon (Windows)

Prérequis : Laragon démarré (Apache + MySQL), PHP 8.3 de Laragon.
Composer n'est pas forcément dans le PATH : utiliser le `composer.phar`
fourni par Laragon.

1. Créer la base de données dans **HeidiSQL** (fourni avec Laragon) :
   se connecter en `root` (sans mot de passe par défaut), puis créer une
   base nommée `presence_employes` (encodage `utf8mb4`).
2. Dans un terminal, depuis le dossier du dépôt :

```bat
cd backend
php C:\laragon\bin\composer\composer.phar install
copy .env.example .env
php artisan key:generate
php artisan migrate --seed
php artisan serve
```

Si `composer` est dans le PATH, `composer install` suffit.
Vérifier dans `.env` : `DB_CONNECTION=mysql`, `DB_DATABASE=presence_employes`,
`DB_USERNAME=root`, `DB_PASSWORD=` (vide, sauf si un mot de passe root a été
défini dans Laragon — dans ce cas le mettre uniquement dans le `.env` local,
jamais dans Git).

Vérifier : ouvrir http://127.0.0.1:8000/api/v1/health
→ `{"data":{"status":"ok"}}`

Depuis le téléphone (même Wi-Fi) : lancer
`php artisan serve --host=0.0.0.0 --port=8000` et utiliser l'adresse IP du PC,
par exemple `http://192.168.1.10:8000/api/v1`.

## Comptes de démonstration (créés par `migrate --seed`)

Mot de passe commun : `password`

| Rôle            | E-mail                        | Matricule |
|-----------------|-------------------------------|-----------|
| Directeur       | directeur@entreprise.example  | DIR-001   |
| Responsable / RH| rh@entreprise.example         | RH-001    |
| Employé         | employe@entreprise.example    | EMP-001   |

Le seeder crée aussi les paramètres par défaut (arrivée 08:00, tolérance
10 min, lundi–vendredi, périmètre de démonstration à Cotonou
6.3703 / 2.3912, rayon 100 m) et les services Direction,
Ressources humaines et Comptabilité. Il est idempotent : on peut le
relancer sans doublons.

## Tests

```bat
php artisan test
```

Les tests utilisent une base SQLite en mémoire (voir `phpunit.xml`),
ils ne touchent pas la base MySQL de Laragon.

## Règles

- Chacun écrit ses routes dans son fichier `routes/api/<module>.php`.
  `routes/api.php` est réservé à Béni et ne fait qu'importer ces fichiers.
- Fichiers communs réservés à Béni : `routes/api.php`, `composer.json`,
  `composer.lock`, `database/seeders/DatabaseSeeder.php`, `.env.example`.
- Ne jamais committer `.env`, `vendor/` ni les logs/caches.

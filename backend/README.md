# Backend — API Laravel (Présence des employés)

Équipe : Béni, Fortuné, Emma. Branche : `back-end` (travail uniquement dans `backend/`).
Contrat d'API : `docs/api.md` à la racine du dépôt. Tâches : issues GitHub #2 à #8.

## Démarrage

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
# Créer la base MySQL "presence_employes", ajuster DB_* dans .env
php artisan migrate
php artisan serve
```

Vérifier : ouvrir http://127.0.0.1:8000/api/v1/health

## Règles

- Chacun écrit ses routes dans son fichier `routes/api/<module>.php`.
  `routes/api.php` est réservé à Béni et ne fait qu'importer ces fichiers.
- Fichiers communs réservés à Béni : `routes/api.php`, `composer.json`,
  `composer.lock`, `database/seeders/DatabaseSeeder.php`, `.env.example`.
- Ne jamais committer `.env`, `vendor/` ni les logs/caches.

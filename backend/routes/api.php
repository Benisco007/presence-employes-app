<?php

use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Routes API — Présence des employés
|--------------------------------------------------------------------------
|
| Base : /api/v1 (préfixe ajouté par Laravel). Contrat complet :
| docs/api.md à la racine du dépôt.
|
| Ce fichier est réservé à Béni : il ne fait qu'importer le fichier de
| routes de chaque module. Chacun écrit ses routes dans SON fichier
| (routes/api/*.php) pour éviter les conflits.
|
*/

Route::get('/health', fn () => response()->json(['data' => ['status' => 'ok']]));

require __DIR__.'/api/auth.php';
require __DIR__.'/api/attendance.php';
require __DIR__.'/api/settings.php';
require __DIR__.'/api/employees.php';
require __DIR__.'/api/departments.php';
require __DIR__.'/api/leave-requests.php';
require __DIR__.'/api/history.php';
require __DIR__.'/api/dashboard.php';
require __DIR__.'/api/reports.php';
require __DIR__.'/api/audit.php';

<?php

use App\Http\Controllers\Api\V1\DashboardController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Tableau de bord du jour.
| Responsable : Emma
|--------------------------------------------------------------------------
|
| Déclarez ici uniquement les routes de ce module, en respectant le
| contrat d'API (docs/api.md à la racine du dépôt, base /api/v1).
| Ce fichier est importé par routes/api.php : ne pas le modifier là-bas.
|
*/

Route::middleware('auth:sanctum')->group(function () {
    Route::get('/dashboard/today', [DashboardController::class, 'today']);
});

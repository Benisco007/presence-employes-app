<?php

use App\Http\Controllers\Api\V1\EmployeeController;
use App\Http\Middleware\EnsureActiveUser;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Gestion des employés par le Directeur.
| Responsable : Fortuné — issue #4
|--------------------------------------------------------------------------
|
| Déclarez ici uniquement les routes de ce module, en respectant le
| contrat d'API (docs/api.md à la racine du dépôt, base /api/v1).
| Ce fichier est importé par routes/api.php : ne pas le modifier là-bas.
|
*/

Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
    Route::get('/employees', [EmployeeController::class, 'index']);
    Route::post('/employees', [EmployeeController::class, 'store']);
    Route::put('/employees/{employee}', [EmployeeController::class, 'update']);
    Route::patch('/employees/{employee}/deactivate', [EmployeeController::class, 'deactivate']);
    Route::patch('/employees/{employee}/activate', [EmployeeController::class, 'activate']);
});

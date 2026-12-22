<?php

use App\Http\Controllers\Api\V1\EmployeeController;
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

Route::middleware(['auth:sanctum', function ($request, $next) {
    if (! $request->user()?->is_active) {
        abort(403, 'Votre compte est désactivé.');
    }

    return $next($request);
}])->group(function () {
    Route::get('/employees', [EmployeeController::class, 'index']);
    Route::post('/employees', [EmployeeController::class, 'store']);
    Route::put('/employees/{employee}', [EmployeeController::class, 'update']);
    Route::patch('/employees/{employee}/deactivate', [EmployeeController::class, 'deactivate']);
    Route::patch('/employees/{employee}/activate', [EmployeeController::class, 'activate']);
});

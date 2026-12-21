<?php

use App\Http\Controllers\Api\V1\DepartmentController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Gestion des services / départements.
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
    Route::get('/departments', [DepartmentController::class, 'index']);
    Route::post('/departments', [DepartmentController::class, 'store']);
    Route::put('/departments/{department}', [DepartmentController::class, 'update']);
});

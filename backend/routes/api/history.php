<?php

use App\Http\Controllers\Api\V1\HistoryController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Historique de présence personnel et d'équipe.
| Responsable : Emma — issue #6
|--------------------------------------------------------------------------
|
| Déclarez ici uniquement les routes de ce module, en respectant le
| contrat d'API (docs/api.md à la racine du dépôt, base /api/v1).
| Ce fichier est importé par routes/api.php : ne pas le modifier là-bas.
|
*/

Route::middleware('auth:sanctum')->group(function () {
    Route::get('/employees/{employee}/attendances', [HistoryController::class, 'employeeAttendances'])
        ->whereNumber('employee');
});
<?php

use App\Http\Controllers\Api\V1\AttendanceCorrectionController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Correction de présence et journal d'audit.
| Responsable : Emma
|--------------------------------------------------------------------------
|
| Déclarez ici uniquement les routes de ce module, en respectant le
| contrat d'API (docs/api.md à la racine du dépôt, base /api/v1).
| Ce fichier est importé par routes/api.php : ne pas le modifier là-bas.
|
*/

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/attendances/{attendance}/correct', [AttendanceCorrectionController::class, 'correct'])
        ->whereNumber('attendance');
    Route::get('/audit-logs', [AttendanceCorrectionController::class, 'auditLogs']);
});

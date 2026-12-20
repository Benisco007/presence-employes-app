<?php

use App\Http\Controllers\Api\V1\AttendanceController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Marquage de présence en ligne et synchronisation hors ligne.
| Responsable : Béni — issue #3
|--------------------------------------------------------------------------
*/

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/attendances', [AttendanceController::class, 'store']);
    Route::get('/attendances/today', [AttendanceController::class, 'today']);
    Route::get('/attendances/history', [AttendanceController::class, 'history']);
});

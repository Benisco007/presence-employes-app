<?php

use App\Http\Controllers\Api\V1\LeaveRequestController;
use App\Http\Middleware\EnsureActiveUser;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Demandes de congé, absence et justification.
| Responsable : Fortuné — issue #5
|--------------------------------------------------------------------------
|
| Déclarez ici uniquement les routes de ce module, en respectant le
| contrat d'API (docs/api.md à la racine du dépôt, base /api/v1).
| Ce fichier est importé par routes/api.php : ne pas le modifier là-bas.
|
*/

Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
    Route::get('/requests', [LeaveRequestController::class, 'index']);
    Route::post('/requests', [LeaveRequestController::class, 'store']);
    Route::post('/requests/{leaveRequest}/attachment', [LeaveRequestController::class, 'attachment']);
    Route::get('/requests/team', [LeaveRequestController::class, 'team']);
    Route::post('/requests/{leaveRequest}/approve', [LeaveRequestController::class, 'approve']);
    Route::post('/requests/{leaveRequest}/reject', [LeaveRequestController::class, 'reject']);

    Route::get('/notifications', function (\Illuminate\Http\Request $request) {
        $notifications = $request->user()->notifications()->latest()->paginate(15);

        return response()->json([
            'data' => $notifications->getCollection()->map(fn ($notification) => [
                'id' => $notification->id,
                'type' => $notification->data['type'] ?? $notification->type,
                'title' => $notification->data['title'] ?? null,
                'body' => $notification->data['body'] ?? null,
                'read_at' => $notification->read_at?->toISOString(),
                'created_at' => $notification->created_at?->toISOString(),
            ]),
            'meta' => [
                'current_page' => $notifications->currentPage(),
                'last_page' => $notifications->lastPage(),
                'per_page' => $notifications->perPage(),
                'total' => $notifications->total(),
            ],
        ]);
    });

    Route::post('/notifications/{notification}/read', function (\Illuminate\Http\Request $request, string $notification) {
        $item = $request->user()->notifications()->where('id', $notification)->firstOrFail();
        $item->markAsRead();

        return response()->json(['data' => ['id' => $item->id, 'read_at' => $item->read_at?->toISOString()]]);
    });
});

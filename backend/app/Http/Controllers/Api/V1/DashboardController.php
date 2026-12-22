<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\DashboardService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    /**
     * Compteurs du jour par statut (Responsable / RH et Directeur).
     */
    public function today(Request $request, DashboardService $dashboard): JsonResponse
    {
        $user = $request->user();

        abort_unless(
            $user->isManager() || $user->isDirector(),
            403,
            'Accès réservé au Responsable / RH et au Directeur.'
        );

        return response()->json(['data' => $dashboard->today()]);
    }
}

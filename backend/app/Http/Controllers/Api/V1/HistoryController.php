<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\History\EmployeeAttendancesRequest;
use App\Http\Resources\AttendanceResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;

class HistoryController extends Controller
{
    private const PER_PAGE = 31;

    /**
     * Historique de présence d'un employé (Responsable / RH et Directeur).
     */
    public function employeeAttendances(EmployeeAttendancesRequest $request, User $employee): JsonResponse
    {
        $filters = $request->validated();

        $page = $employee->attendances()
            ->when($filters['from'] ?? null, fn ($query, $from) => $query->whereDate('attendance_date', '>=', $from))
            ->when($filters['to'] ?? null, fn ($query, $to) => $query->whereDate('attendance_date', '<=', $to))
            ->orderByDesc('attendance_date')
            ->paginate(self::PER_PAGE);

        return response()->json([
            'data' => AttendanceResource::collection($page->getCollection())->resolve($request),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }
}
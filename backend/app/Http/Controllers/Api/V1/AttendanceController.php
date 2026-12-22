<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\AttendanceStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Attendance\StoreAttendanceRequest;
use App\Http\Resources\AttendanceResource;
use App\Services\AttendanceConflictException;
use App\Services\AttendanceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AttendanceController extends Controller
{
    public function __construct(private AttendanceService $attendances) {}

    public function store(StoreAttendanceRequest $request): JsonResponse
    {
        try {
            $result = $this->attendances->record($request->user(), $request->validated());
        } catch (AttendanceConflictException $exception) {
            return response()->json([
                'message' => $exception->getMessage(),
            ], 409);
        }

        return response()->json([
            'data' => new AttendanceResource($result['attendance']),
        ], $result['created'] ? 201 : 200);
    }

    public function today(Request $request): JsonResponse
    {
        $attendance = $request->user()->attendances()
            ->whereDate('attendance_date', now(config('app.timezone'))->toDateString())
            ->first();

        return response()->json([
            'data' => $attendance === null ? null : new AttendanceResource($attendance),
        ]);
    }

    public function history(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'from' => ['sometimes', 'date'],
            'to' => ['sometimes', 'date'],
            'status' => ['sometimes', Rule::enum(AttendanceStatus::class)],
            'per_page' => ['sometimes', 'integer', 'between:1,100'],
        ]);

        $paginator = $request->user()->attendances()
            ->when(isset($filters['from']), fn ($query) => $query->whereDate('attendance_date', '>=', $filters['from']))
            ->when(isset($filters['to']), fn ($query) => $query->whereDate('attendance_date', '<=', $filters['to']))
            ->when(isset($filters['status']), fn ($query) => $query->where('status', $filters['status']))
            ->orderByDesc('attendance_date')
            ->paginate($filters['per_page'] ?? 30);

        return response()->json([
            'data' => AttendanceResource::collection($paginator->items()),
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }
}

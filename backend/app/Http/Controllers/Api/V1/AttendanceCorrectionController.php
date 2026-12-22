<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\AttendanceStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\AttendanceCorrection\CorrectAttendanceRequest;
use App\Http\Resources\AttendanceResource;
use App\Http\Resources\AuditLogResource;
use App\Models\Attendance;
use App\Models\AuditLog;
use App\Services\AuditService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AttendanceCorrectionController extends Controller
{
    private const PER_PAGE = 20;

    /**
     * Corrige le statut d'une présence existante et trace la correction.
     * Une correction ne crée jamais de présence : elle modifie une ligne déjà enregistrée.
     */
    public function correct(
        CorrectAttendanceRequest $request,
        Attendance $attendance,
        AuditService $audit,
    ): JsonResponse {
        $newStatus = AttendanceStatus::from($request->validated('status'));
        $oldStatus = $attendance->status;

        if ($oldStatus === $newStatus) {
            $message = 'La présence a déjà ce statut.';

            return response()->json([
                'message' => $message,
                'errors' => ['status' => [$message]],
            ], 422);
        }

        DB::transaction(function () use ($request, $attendance, $audit, $newStatus, $oldStatus): void {
            $attendance->update(['status' => $newStatus]);

            $audit->record(
                actor: $request->user(),
                action: 'attendance.corrected',
                subject: $attendance,
                oldValues: ['status' => $oldStatus?->value],
                newValues: ['status' => $newStatus->value],
                reason: $request->validated('reason'),
            );
        });

        return response()->json([
            'data' => (new AttendanceResource($attendance->refresh()))->resolve($request),
        ]);
    }

    /**
     * Journal d'audit, du plus récent au plus ancien (Responsable / RH et Directeur).
     */
    public function auditLogs(Request $request): JsonResponse
    {
        $user = $request->user();

        abort_unless(
            $user->isManager() || $user->isDirector(),
            403,
            'Accès réservé au Responsable / RH et au Directeur.'
        );

        $page = AuditLog::query()
            ->with('actor')
            ->latest('created_at')
            ->latest('id')
            ->paginate(self::PER_PAGE);

        return response()->json([
            'data' => AuditLogResource::collection($page->getCollection())->resolve($request),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }
}

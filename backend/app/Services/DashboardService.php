<?php

namespace App\Services;

use App\Enums\AttendanceStatus;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class DashboardService
{
    /**
     * Nombre de présences enregistrées pour une journée, par statut.
     *
     * @return array{present: int, late: int, absent: int, on_leave: int, to_verify: int}
     */
    public function today(?Carbon $date = null): array
    {
        $date ??= Carbon::today();

        $counts = DB::table('attendances')
            ->whereDate('attendance_date', $date->toDateString())
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        return [
            'present' => (int) ($counts[AttendanceStatus::Present->value] ?? 0),
            'late' => (int) ($counts[AttendanceStatus::Late->value] ?? 0),
            'absent' => (int) ($counts[AttendanceStatus::Absent->value] ?? 0),
            'on_leave' => (int) ($counts[AttendanceStatus::Leave->value] ?? 0),
            'to_verify' => (int) ($counts[AttendanceStatus::ToVerify->value] ?? 0),
        ];
    }
}

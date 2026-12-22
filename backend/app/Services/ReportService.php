<?php

namespace App\Services;

use Illuminate\Database\Query\Builder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class ReportService
{
    /**
     * Requête de rapport : présences filtrées, avec l'employé et son service.
     *
     * @param  array<string, mixed>  $filters  from, to, department_id, status
     */
    public function query(array $filters): Builder
    {
        return DB::table('attendances')
            ->join('users', 'users.id', '=', 'attendances.user_id')
            ->leftJoin('departments', 'departments.id', '=', 'users.department_id')
            ->select([
                'attendances.id',
                'attendances.attendance_date',
                'attendances.captured_at',
                'attendances.status',
                'users.id as user_id',
                'users.name as employee_name',
                'users.matricule',
                'departments.name as department_name',
            ])
            ->when($filters['from'] ?? null, fn ($query, $from) => $query->whereDate('attendances.attendance_date', '>=', $from))
            ->when($filters['to'] ?? null, fn ($query, $to) => $query->whereDate('attendances.attendance_date', '<=', $to))
            ->when($filters['department_id'] ?? null, fn ($query, $id) => $query->where('users.department_id', $id))
            ->when($filters['status'] ?? null, fn ($query, $status) => $query->where('attendances.status', $status))
            ->orderByDesc('attendances.attendance_date')
            ->orderBy('users.name')
            ->orderByDesc('attendances.id');
    }

    /**
     * Ligne de rapport au format JSON de l'API.
     *
     * @return array<string, mixed>
     */
    public function row(object $row): array
    {
        return [
            'id' => (int) $row->id,
            'attendance_date' => Carbon::parse($row->attendance_date)->format('Y-m-d'),
            'captured_at' => $row->captured_at ? Carbon::parse($row->captured_at)->toIso8601String() : null,
            'status' => $row->status,
            'employee' => [
                'id' => (int) $row->user_id,
                'name' => $row->employee_name,
                'matricule' => $row->matricule,
            ],
            'department' => $row->department_name,
        ];
    }
}

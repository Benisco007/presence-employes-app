<?php

namespace App\Models;

use App\Enums\AttendanceStatus;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'user_id',
    'attendance_date',
    'captured_at',
    'received_at',
    'latitude',
    'longitude',
    'gps_accuracy',
    'biometric_verified',
    'is_mock_location',
    'status',
    'sync_status',
])]
class Attendance extends Model
{
    protected $attributes = [
        'is_mock_location' => false,
        'sync_status' => 'synced',
    ];

    protected function casts(): array
    {
        return [
            'attendance_date' => 'date:Y-m-d',
            'captured_at' => 'datetime',
            'received_at' => 'datetime',
            'latitude' => 'float',
            'longitude' => 'float',
            'gps_accuracy' => 'float',
            'biometric_verified' => 'boolean',
            'is_mock_location' => 'boolean',
            'status' => AttendanceStatus::class,
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}

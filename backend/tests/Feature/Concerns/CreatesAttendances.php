<?php

namespace Tests\Feature\Concerns;

use App\Enums\AttendanceStatus;
use App\Models\Attendance;
use App\Models\User;
use Illuminate\Support\Str;

trait CreatesAttendances
{
    protected function makeAttendance(
        User $user,
        string $date,
        AttendanceStatus $status = AttendanceStatus::Present,
    ): Attendance {
        return Attendance::create([
            'client_uuid' => (string) Str::uuid(),
            'user_id' => $user->id,
            'attendance_date' => $date,
            'captured_at' => $date.' 07:58:00',
            'received_at' => $date.' 07:58:04',
            'latitude' => 6.3703,
            'longitude' => 2.3912,
            'gps_accuracy' => 12.5,
            'biometric_verified' => true,
            'is_mock_location' => false,
            'status' => $status,
        ]);
    }
}

<?php

namespace App\Http\Resources;

use App\Models\Attendance;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Attendance
 */
class AttendanceResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $timezone = config('app.timezone');

        return [
            'id' => $this->id,
            'client_uuid' => $this->client_uuid,
            'user_id' => $this->user_id,
            'attendance_date' => $this->attendance_date?->format('Y-m-d'),
            'captured_at' => $this->captured_at?->setTimezone($timezone)->toIso8601String(),
            'received_at' => $this->received_at?->setTimezone($timezone)->toIso8601String(),
            'latitude' => (float) $this->latitude,
            'longitude' => (float) $this->longitude,
            'gps_accuracy' => $this->gps_accuracy === null ? null : (float) $this->gps_accuracy,
            'biometric_verified' => (bool) $this->biometric_verified,
            'is_mock_location' => (bool) $this->is_mock_location,
            'status' => $this->status?->value,
            'sync_status' => $this->sync_status,
        ];
    }
}

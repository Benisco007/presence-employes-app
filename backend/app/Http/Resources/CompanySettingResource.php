<?php

namespace App\Http\Resources;

use App\Models\CompanySetting;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin CompanySetting
 */
class CompanySettingResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'expected_arrival_time' => substr((string) $this->expected_arrival_time, 0, 5),
            'late_tolerance_minutes' => (int) $this->late_tolerance_minutes,
            'working_days' => array_map('intval', $this->working_days ?? [1, 2, 3, 4, 5]),
            'company_latitude' => $this->company_latitude === null
                ? null
                : (float) $this->company_latitude,
            'company_longitude' => $this->company_longitude === null
                ? null
                : (float) $this->company_longitude,
            'allowed_radius_meters' => (int) $this->allowed_radius_meters,
        ];
    }
}

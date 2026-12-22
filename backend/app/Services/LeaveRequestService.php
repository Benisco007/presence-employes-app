<?php

namespace App\Services;

use App\Models\LeaveRequest;

class LeaveRequestService
{
    public function hasOverlap(int $userId, string $startDate, string $endDate): bool
    {
        return LeaveRequest::query()
            ->where('user_id', $userId)
            ->where('status', '!=', 'rejected')
            ->where('start_date', '<=', $endDate)
            ->where('end_date', '>=', $startDate)
            ->exists();
    }
}

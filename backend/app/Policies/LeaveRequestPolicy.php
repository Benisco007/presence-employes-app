<?php

namespace App\Policies;

use App\Models\LeaveRequest;
use App\Models\User;

class LeaveRequestPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->isDirector() || $user->isManager();
    }

    public function viewOwn(User $user, LeaveRequest $leaveRequest): bool
    {
        return $leaveRequest->user_id === $user->id;
    }

    public function viewTeam(User $user): bool
    {
        return $user->isDirector() || $user->isManager();
    }

    public function review(User $user, LeaveRequest $leaveRequest): bool
    {
        if (! $user->isDirector() && ! $user->isManager()) {
            return false;
        }

        if ($leaveRequest->user_id === $user->id) {
            return false;
        }

        if ($user->isDirector()) {
            return true;
        }

        return $leaveRequest->user?->department_id !== null
            && $leaveRequest->user->department_id === $user->department_id;
    }
}

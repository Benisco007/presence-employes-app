<?php

namespace App\Policies;

use App\Models\User;

class EmployeePolicy
{
    public function viewAny(User $user): bool
    {
        return $user->isDirector() || $user->isManager();
    }

    public function create(User $user): bool
    {
        return $user->isDirector();
    }

    public function update(User $user, User $employee): bool
    {
        return $user->isDirector();
    }

    public function manage(User $user, ?User $employee = null): bool
    {
        return $user->isDirector();
    }

    public function view(User $user): bool
    {
        return $user->isDirector() || $user->isManager();
    }
}

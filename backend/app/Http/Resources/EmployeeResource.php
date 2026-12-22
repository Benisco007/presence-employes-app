<?php

namespace App\Http\Resources;

use App\Models\Department;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin User */
class EmployeeResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $department = $this->department_id
            ? Department::query()->find($this->department_id)
            : null;

        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone' => $this->phone,
            'matricule' => $this->matricule,
            'role' => $this->role?->value,
            'department' => $department ? ['id' => $department->id, 'name' => $department->name] : null,
            'is_active' => (bool) $this->is_active,
        ];
    }
}

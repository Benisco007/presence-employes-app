<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\DB;

/**
 * @mixin User
 */
class UserResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone' => $this->phone,
            'matricule' => $this->matricule,
            'role' => $this->role?->value,
            'department' => $this->department(),
            'is_active' => (bool) $this->is_active,
        ];
    }

    /**
     * Le modèle Department appartient à Fortuné : on lit id/name
     * directement en base pour ne pas dépendre de sa classe.
     *
     * @return array{id: int, name: string}|null
     */
    private function department(): ?array
    {
        if ($this->department_id === null) {
            return null;
        }

        $department = DB::table('departments')
            ->where('id', $this->department_id)
            ->first(['id', 'name']);

        return $department === null
            ? null
            : ['id' => (int) $department->id, 'name' => $department->name];
    }
}

<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\UserRole;
use App\Http\Controllers\Controller;
use App\Http\Requests\Employee\StoreEmployeeRequest;
use App\Http\Requests\Employee\UpdateEmployeeRequest;
use App\Http\Resources\EmployeeResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Str;

class EmployeeController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        Gate::authorize('viewAny', User::class);

        $employees = User::query()
            ->when($request->filled('search'), function ($query) use ($request) {
                $search = $request->string('search')->toString();
                $query->where(function ($query) use ($search) {
                    $query->where('name', 'like', "%{$search}%")
                        ->orWhere('email', 'like', "%{$search}%")
                        ->orWhere('matricule', 'like', "%{$search}%");
                });
            })
            ->when($request->filled('department_id'), fn ($query) => $query->where('department_id', $request->integer('department_id')))
            ->when($request->filled('role'), function ($query) use ($request) {
                $role = UserRole::tryFrom($request->string('role')->toString());
                abort_if($role === null, 422, 'Le rôle est invalide.');
                $query->where('role', $role->value);
            })
            ->orderBy('name')
            ->paginate((int) $request->integer('per_page', 15));

        return EmployeeResource::collection($employees);
    }

    public function store(StoreEmployeeRequest $request): JsonResponse
    {
        Gate::authorize('create', User::class);

        $employee = User::create([
            ...$request->validated(),
            'matricule' => $this->generateMatricule(),
            'is_active' => true,
        ]);

        return response()->json([
            'data' => new EmployeeResource($employee),
        ], 201);
    }

    public function update(UpdateEmployeeRequest $request, User $employee): JsonResponse
    {
        Gate::authorize('update', $employee);

        $employee->update($request->validated());

        return response()->json([
            'data' => new EmployeeResource($employee->refresh()),
        ]);
    }

    public function deactivate(Request $request, User $employee): JsonResponse
    {
        Gate::authorize('manage', $employee);
        $employee->update(['is_active' => false]);

        return response()->json([
            'data' => new EmployeeResource($employee->refresh()),
        ]);
    }

    public function activate(Request $request, User $employee): JsonResponse
    {
        Gate::authorize('manage', $employee);
        $employee->update(['is_active' => true]);

        return response()->json([
            'data' => new EmployeeResource($employee->refresh()),
        ]);
    }

    private function generateMatricule(): string
    {
        do {
            $matricule = 'EMP-'.Str::upper(Str::random(8));
        } while (User::where('matricule', $matricule)->exists());

        return $matricule;
    }
}

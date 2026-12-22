<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\DepartmentResource;
use App\Models\Department;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class DepartmentController extends Controller
{
    public function index(): AnonymousResourceCollection
    {
        return DepartmentResource::collection(
            Department::query()->orderBy('name')->get()
        );
    }

    public function store(Request $request): JsonResponse
    {
        if (! $request->user()->isDirector()) {
            return response()->json([
                'message' => 'Seul le Directeur peut créer un service.',
            ], 403);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
        ]);

        $department = Department::create($validated);

        return response()->json([
            'data' => new DepartmentResource($department),
        ], 201);
    }

    public function update(Request $request, Department $department): JsonResponse
    {
        if (! $request->user()->isDirector()) {
            return response()->json([
                'message' => 'Seul le Directeur peut modifier un service.',
            ], 403);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
        ]);

        $department->update($validated);

        return response()->json([
            'data' => new DepartmentResource($department->refresh()),
        ]);
    }
}

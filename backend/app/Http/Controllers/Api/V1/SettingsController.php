<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Settings\UpdateSettingsRequest;
use App\Http\Resources\CompanySettingResource;
use App\Models\CompanySetting;
use Illuminate\Http\JsonResponse;

class SettingsController extends Controller
{
    public function show(): JsonResponse
    {
        return response()->json([
            'data' => new CompanySettingResource(CompanySetting::current()),
        ]);
    }

    public function update(UpdateSettingsRequest $request): JsonResponse
    {
        if (! $request->user()->isDirector()) {
            return response()->json([
                'message' => 'Seul le Directeur peut modifier les paramètres de l\'entreprise.',
            ], 403);
        }

        $settings = CompanySetting::current();
        $data = $request->validated();

        if (isset($data['expected_arrival_time'])) {
            $data['expected_arrival_time'] .= ':00';
        }
        if (isset($data['working_days'])) {
            $data['working_days'] = array_values(array_map('intval', $data['working_days']));
            sort($data['working_days']);
        }

        $settings->update($data);

        return response()->json([
            'data' => new CompanySettingResource($settings->refresh()),
        ]);
    }
}

<?php

namespace App\Http\Requests\Settings;

use Illuminate\Foundation\Http\FormRequest;

class UpdateSettingsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'expected_arrival_time' => ['sometimes', 'date_format:H:i'],
            'late_tolerance_minutes' => ['sometimes', 'integer', 'between:0,180'],
            'working_days' => ['sometimes', 'array', 'min:1'],
            'working_days.*' => ['integer', 'between:1,7', 'distinct'],
            'company_latitude' => ['sometimes', 'nullable', 'numeric', 'between:-90,90'],
            'company_longitude' => ['sometimes', 'nullable', 'numeric', 'between:-180,180'],
            'allowed_radius_meters' => ['sometimes', 'integer', 'between:10,5000'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'expected_arrival_time.date_format' => 'L\'heure d\'arrivée doit être au format HH:MM.',
            'late_tolerance_minutes.between' => 'La tolérance doit être comprise entre 0 et 180 minutes.',
            'working_days.array' => 'Les jours travaillés doivent être une liste de jours.',
            'working_days.min' => 'Sélectionnez au moins un jour travaillé.',
            'working_days.*.between' => 'Chaque jour travaillé doit être compris entre 1 (lundi) et 7 (dimanche).',
            'working_days.*.distinct' => 'Les jours travaillés ne doivent pas contenir de doublon.',
            'company_latitude.between' => 'La latitude de l\'entreprise doit être comprise entre -90 et 90.',
            'company_longitude.between' => 'La longitude de l\'entreprise doit être comprise entre -180 et 180.',
            'allowed_radius_meters.between' => 'Le rayon autorisé doit être compris entre 10 et 5000 mètres.',
        ];
    }
}

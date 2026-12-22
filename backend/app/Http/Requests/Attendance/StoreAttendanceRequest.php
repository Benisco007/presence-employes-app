<?php

namespace App\Http\Requests\Attendance;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreAttendanceRequest extends FormRequest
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
            'client_uuid' => ['required', 'uuid'],
            'captured_at' => ['required', 'date'],
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'gps_accuracy' => ['nullable', 'numeric', 'min:0'],
            // L'empreinte est vérifiée localement par le téléphone :
            // sans validation biométrique, aucune présence n'est acceptée.
            'biometric_verified' => ['required', 'boolean', Rule::in([true])],
            'is_mock_location' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'client_uuid.required' => 'L\'identifiant de présence est obligatoire.',
            'client_uuid.uuid' => 'L\'identifiant de présence n\'est pas valide.',
            'captured_at.required' => 'L\'heure du marquage est obligatoire.',
            'captured_at.date' => 'L\'heure du marquage n\'est pas valide.',
            'latitude.required' => 'La latitude est obligatoire.',
            'latitude.between' => 'La latitude doit être comprise entre -90 et 90.',
            'longitude.required' => 'La longitude est obligatoire.',
            'longitude.between' => 'La longitude doit être comprise entre -180 et 180.',
            'gps_accuracy.min' => 'La précision GPS ne peut pas être négative.',
            'biometric_verified.required' => 'La vérification par empreinte digitale est obligatoire.',
            'biometric_verified.in' => 'La présence ne peut pas être marquée sans empreinte digitale validée.',
        ];
    }
}

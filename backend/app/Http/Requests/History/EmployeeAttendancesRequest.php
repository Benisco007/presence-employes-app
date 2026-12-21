<?php

namespace App\Http\Requests\History;

use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Http\FormRequest;

class EmployeeAttendancesRequest extends FormRequest
{
    public function authorize(): bool
    {
        $user = $this->user();

        return $user !== null && ($user->isManager() || $user->isDirector());
    }

    /**
     * @return array<string, array<int, string>>
     */
    public function rules(): array
    {
        return [
            'from' => ['nullable', 'date_format:Y-m-d'],
            'to' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:from'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'from.date_format' => 'La date de début doit avoir le format AAAA-MM-JJ.',
            'to.date_format' => 'La date de fin doit avoir le format AAAA-MM-JJ.',
            'to.after_or_equal' => 'La date de fin doit être postérieure ou égale à la date de début.',
        ];
    }

    protected function failedAuthorization(): void
    {
        throw new AuthorizationException('Accès réservé au Responsable / RH et au Directeur.');
    }
}
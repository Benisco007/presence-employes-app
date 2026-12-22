<?php

namespace App\Http\Requests\Report;

use App\Enums\AttendanceStatus;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ReportRequest extends FormRequest
{
    public function authorize(): bool
    {
        $user = $this->user();

        return $user !== null && ($user->isManager() || $user->isDirector());
    }

    /**
     * @return array<string, array<int, mixed>>
     */
    public function rules(): array
    {
        return [
            'from' => ['nullable', 'date_format:Y-m-d'],
            'to' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:from'],
            'department_id' => ['nullable', 'integer', 'min:1'],
            'status' => ['nullable', Rule::enum(AttendanceStatus::class)],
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
            'department_id.integer' => 'Le service doit être un identifiant numérique.',
            'status.enum' => 'Le statut demandé n\'existe pas.',
        ];
    }

    protected function failedAuthorization(): void
    {
        throw new AuthorizationException('Accès réservé au Responsable / RH et au Directeur.');
    }
}

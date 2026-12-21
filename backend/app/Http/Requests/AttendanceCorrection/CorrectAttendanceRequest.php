<?php

namespace App\Http\Requests\AttendanceCorrection;

use App\Enums\AttendanceStatus;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CorrectAttendanceRequest extends FormRequest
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
            'status' => ['required', Rule::enum(AttendanceStatus::class)],
            'reason' => ['required', 'string', 'min:5', 'max:500'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'status.required' => 'Le nouveau statut est obligatoire.',
            'status.enum' => 'Le statut demandé n\'existe pas.',
            'reason.required' => 'Le motif de la correction est obligatoire.',
            'reason.min' => 'Le motif doit contenir au moins 5 caractères.',
            'reason.max' => 'Le motif ne peut pas dépasser 500 caractères.',
        ];
    }

    protected function failedAuthorization(): void
    {
        throw new AuthorizationException('Accès réservé au Responsable / RH et au Directeur.');
    }
}

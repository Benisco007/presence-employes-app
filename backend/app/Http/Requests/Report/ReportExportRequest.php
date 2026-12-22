<?php

namespace App\Http\Requests\Report;

use Illuminate\Validation\Rule;

class ReportExportRequest extends ReportRequest
{
    /**
     * @return array<string, array<int, mixed>>
     */
    public function rules(): array
    {
        return array_merge(parent::rules(), [
            'format' => ['required', Rule::in(['csv', 'pdf'])],
        ]);
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return array_merge(parent::messages(), [
            'format.required' => 'Le format d\'export est obligatoire (csv ou pdf).',
            'format.in' => 'Le format d\'export doit être csv ou pdf.',
        ]);
    }
}

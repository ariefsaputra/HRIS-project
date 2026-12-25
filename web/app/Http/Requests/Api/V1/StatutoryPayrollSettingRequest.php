<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StatutoryPayrollSettingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        $amount = ['string', 'regex:/\A[1-9][0-9]{0,15}(?:\.[0-9]{1,2})?\z/'];

        return [
            'effective_month' => ['required', 'date_format:Y-m', 'after_or_equal:2024-01'],
            'overtime_enabled' => ['required', 'boolean:strict'],
            'bpjs_enabled' => ['required', 'boolean:strict'],
            'income_tax_enabled' => ['required', 'boolean:strict'],
            'jkk_rate' => ['required', 'string', Rule::in(config('statutory_payroll.bpjs.jkk_rates'))],
            'pension_wage_cap' => ['required', ...$amount],
            'health_wage_cap' => ['required', ...$amount],
            'health_wage_floor' => ['nullable', ...$amount],
            'tenant_id' => ['prohibited'],
            'revision' => ['prohibited'],
        ];
    }
}

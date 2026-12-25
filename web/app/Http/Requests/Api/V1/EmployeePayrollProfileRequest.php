<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class EmployeePayrollProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'ptkp_status' => ['required', 'string', Rule::in(array_keys(config('statutory_payroll.ptkp')))],
            'bpjs_employment' => ['required', 'boolean:strict'],
            'bpjs_pension' => ['required', 'boolean:strict'],
            'bpjs_health' => ['required', 'boolean:strict'],
            'tenant_id' => ['prohibited'],
            'employee_id' => ['prohibited'],
        ];
    }
}

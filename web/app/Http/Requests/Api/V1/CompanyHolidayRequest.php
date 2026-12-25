<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class CompanyHolidayRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, array<int, string>>
     */
    public function rules(): array
    {
        return [
            'holidays' => ['required', 'list', 'max:100'],
            'holidays.*.date' => ['required', 'date_format:Y-m-d', 'distinct', 'after_or_equal:2000-01-01', 'before_or_equal:2100-12-31'],
            'holidays.*.name' => ['required', 'string', 'max:120'],
            'tenant_id' => ['prohibited'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return ['holidays.*.date' => 'tanggal', 'holidays.*.name' => 'nama hari libur'];
    }
}

<?php

namespace App\Http\Requests\Api\V1;

class AttendanceSummaryRequest extends AttendanceReportRequest
{
    /** @return array<string, mixed> */
    public function rules(): array
    {
        $rules = parent::rules();
        unset($rules['work_location_id'], $rules['status']);

        return [...$rules, 'search' => ['sometimes', 'string', 'max:255']];
    }
}

<?php

namespace App\Http\Resources\Api\V1;

use App\Models\EmployeeAttendanceLocationAssignment;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin EmployeeAttendanceLocationAssignment */
class EmployeeAdditionalLocationResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'employee_id' => $this->employee_id,
            'work_location_id' => $this->work_location_id,
            'work_location_name' => $this->workLocation->name,
            'effective_from' => $this->effective_from->toDateString(),
            'effective_to' => $this->effective_to?->toDateString(),
        ];
    }
}

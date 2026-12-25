<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class EmployeePayrollProfileResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'employee_id' => $this->employee_id, 'ptkp_status' => $this->ptkp_status,
            'bpjs_employment' => $this->bpjs_employment, 'bpjs_pension' => $this->bpjs_pension,
            'bpjs_health' => $this->bpjs_health, 'updated_at' => $this->updated_at,
        ];
    }
}

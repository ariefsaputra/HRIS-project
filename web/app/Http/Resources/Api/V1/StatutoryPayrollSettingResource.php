<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class StatutoryPayrollSettingResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id, 'effective_month' => $this->effective_date->format('Y-m'), 'revision' => $this->revision,
            'overtime_enabled' => $this->overtime_enabled, 'bpjs_enabled' => $this->bpjs_enabled,
            'income_tax_enabled' => $this->income_tax_enabled, 'jkk_rate' => $this->jkk_rate,
            'pension_wage_cap' => $this->pension_wage_cap, 'health_wage_cap' => $this->health_wage_cap,
            'health_wage_floor' => $this->health_wage_floor, 'created_at' => $this->created_at,
        ];
    }
}

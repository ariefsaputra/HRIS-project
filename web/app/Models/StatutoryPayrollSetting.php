<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'tenant_id', 'effective_date', 'revision', 'overtime_enabled', 'bpjs_enabled', 'income_tax_enabled',
    'jkk_rate', 'pension_wage_cap', 'health_wage_cap', 'health_wage_floor', 'created_by_user_id',
])]
class StatutoryPayrollSetting extends Model
{
    use HasUuids;

    /** @return array<string, string> */
    protected function casts(): array
    {
        return [
            'effective_date' => 'date', 'revision' => 'integer',
            'overtime_enabled' => 'boolean', 'bpjs_enabled' => 'boolean', 'income_tax_enabled' => 'boolean',
            'jkk_rate' => 'decimal:2', 'pension_wage_cap' => 'decimal:2',
            'health_wage_cap' => 'decimal:2', 'health_wage_floor' => 'decimal:2',
        ];
    }
}

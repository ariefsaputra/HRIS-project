<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['tenant_id', 'employee_id', 'ptkp_status', 'bpjs_employment', 'bpjs_pension', 'bpjs_health'])]
class EmployeePayrollProfile extends Model
{
    use HasUuids;

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['bpjs_employment' => 'boolean', 'bpjs_pension' => 'boolean', 'bpjs_health' => 'boolean'];
    }
}

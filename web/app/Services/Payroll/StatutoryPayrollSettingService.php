<?php

namespace App\Services\Payroll;

use App\Models\Employee;
use App\Models\EmployeePayrollProfile;
use App\Models\StatutoryPayrollSetting;
use App\Models\User;
use App\Tenancy\TenantContext;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Support\Facades\DB;

class StatutoryPayrollSettingService
{
    public function __construct(private readonly TenantContext $tenantContext) {}

    public function history(int $perPage): LengthAwarePaginator
    {
        return StatutoryPayrollSetting::query()->where('tenant_id', $this->tenantContext->current()->id)
            ->orderByDesc('effective_date')->orderByDesc('revision')->paginate(min(max($perPage, 1), 100));
    }

    /** @param array<string, mixed> $input */
    public function create(User $actor, array $input): StatutoryPayrollSetting
    {
        return DB::transaction(function () use ($actor, $input): StatutoryPayrollSetting {
            $tenant = $this->tenantContext->current();
            DB::table('tenants')->where('id', $tenant->id)->lockForUpdate()->first();
            $date = $input['effective_month'].'-01';
            $last = StatutoryPayrollSetting::query()->where('tenant_id', $tenant->id)
                ->whereDate('effective_date', $date)->max('revision');
            unset($input['effective_month']);

            return StatutoryPayrollSetting::query()->create([
                ...$input, 'tenant_id' => $tenant->id, 'effective_date' => $date,
                'revision' => (int) $last + 1, 'created_by_user_id' => $actor->id,
            ]);
        });
    }

    public function profile(string $employeeId): ?EmployeePayrollProfile
    {
        $employee = $this->employee($employeeId);

        return EmployeePayrollProfile::query()->where('tenant_id', $employee->tenant_id)
            ->where('employee_id', $employee->id)->first();
    }

    /** @param array<string, mixed> $input */
    public function saveProfile(User $actor, string $employeeId, array $input): EmployeePayrollProfile
    {
        return DB::transaction(function () use ($actor, $employeeId, $input): EmployeePayrollProfile {
            $employee = $this->employee($employeeId, true);
            $profile = EmployeePayrollProfile::query()->firstOrNew([
                'tenant_id' => $employee->tenant_id, 'employee_id' => $employee->id,
            ]);
            $profile->fill($input);
            $changed = array_keys($profile->getDirty());
            $profile->save();
            if ($changed !== []) {
                $employee->changeEvents()->create([
                    'tenant_id' => $employee->tenant_id, 'actor_user_id' => $actor->id,
                    'event_type' => 'payroll_profile_saved',
                    'changed_fields' => array_values(array_intersect($changed, array_keys($input))),
                    'context' => ['profile_id' => $profile->id],
                ]);
            }

            return $profile;
        });
    }

    private function employee(string $id, bool $lock = false): Employee
    {
        $query = Employee::query()->where('tenant_id', $this->tenantContext->current()->id);
        if ($lock) {
            $query->lockForUpdate();
        }

        return $query->findOrFail($id);
    }
}

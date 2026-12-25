<?php

namespace App\Services\Leave;

use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\LeaveBalance;
use App\Models\LeaveType;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Throwable;

/**
 * Creates each employee's balance for the current year once, from the leave
 * type's yearly rules. A balance that already exists, including one an owner
 * set by hand, is never changed.
 */
class AnnualLeaveGrantService
{
    /**
     * @return array{granted: int, failed: int}
     */
    public function grantDue(): array
    {
        $result = ['granted' => 0, 'failed' => 0];
        $types = LeaveType::query()->where('is_active', true)->where('tracks_balance', true)
            ->whereNotNull('annual_allocation_days')->get();

        foreach ($types as $type) {
            $today = Carbon::now($this->timezone($type->tenant_id));
            $employees = Employee::query()->where('tenant_id', $type->tenant_id)->where('status', 'active')
                ->whereDate('join_date', '<=', $today->copy()->subMonthsNoOverflow($type->min_service_months)->toDateString())
                ->whereNotExists(fn ($query) => $query->from('leave_balances')
                    ->whereColumn('leave_balances.employee_id', 'employees.id')
                    ->where('leave_balances.leave_type_id', $type->id)
                    ->where('leave_balances.year', $today->year));
            foreach ($employees->lazyById(200) as $employee) {
                try {
                    $result['granted'] += (int) $this->grant($type, $employee, $today->year);
                } catch (Throwable $exception) {
                    report($exception);
                    $result['failed']++;
                }
            }
        }

        return $result;
    }

    private function grant(LeaveType $type, Employee $employee, int $year): bool
    {
        return DB::transaction(function () use ($type, $employee, $year): bool {
            // Manual allocation takes the same lock before reading the balance.
            Employee::query()->whereKey($employee->id)->lockForUpdate()->firstOrFail();
            $balances = LeaveBalance::query()->where('tenant_id', $type->tenant_id)
                ->where('employee_id', $employee->id)->where('leave_type_id', $type->id);
            if ((clone $balances)->where('year', $year)->exists()) {
                return false;
            }
            $previous = (clone $balances)->where('year', $year - 1)->lockForUpdate()->first();
            $unused = $previous === null ? 0 : $previous->allocated_days - $previous->reserved_days - $previous->used_days;
            $carriedOver = min(max($unused, 0), $type->max_carryover_days);
            $allocated = $type->annual_allocation_days + $carriedOver;

            $balance = LeaveBalance::query()->create([
                'tenant_id' => $type->tenant_id, 'employee_id' => $employee->id, 'leave_type_id' => $type->id,
                'year' => $year, 'allocated_days' => $allocated, 'carried_over_days' => $carriedOver,
            ]);
            DB::table('leave_balance_events')->insert([
                'id' => (string) Str::uuid(), 'tenant_id' => $type->tenant_id, 'leave_balance_id' => $balance->id,
                'actor_user_id' => null, 'previous_allocation' => 0, 'new_allocation' => $allocated, 'created_at' => now(),
            ]);

            return true;
        }, 3);
    }

    private function timezone(string $tenantId): string
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $tenantId)->value('timezone');

        return is_string($timezone) && in_array($timezone, timezone_identifiers_list(), true) ? $timezone : 'UTC';
    }
}

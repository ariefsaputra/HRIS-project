<?php

namespace App\Services\Attendance;

use App\Models\AttendanceDefaultConfiguration;
use App\Models\CompanyHoliday;
use App\Models\Employee;
use App\Models\EmployeeScheduleAssignment;
use App\Models\Tenant;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Classifies local dates per employee from schedules and company holidays,
 * without resolving locations or clock windows.
 */
class WorkdayCalendarService
{
    public const WORKING = 'working';

    public const DAY_OFF = 'day_off';

    public const HOLIDAY = 'holiday';

    public const UNSCHEDULED = 'unscheduled';

    /**
     * @param  Collection<int, Employee>  $employees
     * @return array<string, array<string, string>> Day kinds by employee ID and date.
     */
    public function days(Tenant $tenant, Collection $employees, string $from, string $to): array
    {
        $holidays = $this->holidays($tenant, $from, $to);
        $assignments = EmployeeScheduleAssignment::query()
            ->where('tenant_id', $tenant->getKey())
            ->whereIn('employee_id', $employees->pluck('id')->all())
            ->whereDate('effective_from', '<=', $to)
            ->where(fn ($query) => $query->whereNull('effective_to')->orWhereDate('effective_to', '>=', $from))
            ->get()->groupBy('employee_id');
        $defaults = AttendanceDefaultConfiguration::query()
            ->where('tenant_id', $tenant->getKey())
            ->whereDate('effective_from', '<=', $to)
            ->orderByDesc('effective_from')->orderByDesc('id')->get();
        $weekdays = $this->weekdays($tenant, $assignments->flatten()->pluck('work_schedule_id')
            ->merge($defaults->pluck('work_schedule_id'))->unique()->all());

        $result = [];
        foreach ($employees as $employee) {
            $joined = Carbon::parse($employee->join_date)->toDateString();
            $own = $assignments->get($employee->getKey(), collect());
            for ($date = $from; $date <= $to; $date = Carbon::parse($date)->addDay()->toDateString()) {
                $scheduleId = $own->first(fn (EmployeeScheduleAssignment $item): bool => $item->effective_from->toDateString() <= $date
                        && ($item->effective_to === null || $item->effective_to->toDateString() >= $date))?->work_schedule_id
                    ?? $defaults->first(fn (AttendanceDefaultConfiguration $item): bool => $item->effective_from->toDateString() <= $date)?->work_schedule_id;
                $working = $date < $joined ? null : ($weekdays[$scheduleId][Carbon::parse($date)->isoWeekday()] ?? null);

                $result[$employee->getKey()][$date] = match (true) {
                    $working === false => self::DAY_OFF,
                    $holidays->has($date) => self::HOLIDAY,
                    $working === true => self::WORKING,
                    default => self::UNSCHEDULED,
                };
            }
        }

        return $result;
    }

    /**
     * Days a leave request takes from its balance. Days without a schedule count,
     * so a company that has not set schedules keeps calendar-day counting.
     */
    public function leaveDays(Tenant $tenant, Employee $employee, string $from, string $to): int
    {
        $days = $this->days($tenant, collect([$employee]), $from, $to)[$employee->getKey()];

        return count(array_filter($days, fn (string $kind): bool => in_array($kind, [self::WORKING, self::UNSCHEDULED], true)));
    }

    /**
     * @return Collection<string, string> Holiday names by date.
     */
    public function holidays(Tenant $tenant, string $from, string $to): Collection
    {
        return CompanyHoliday::query()->where('tenant_id', $tenant->getKey())
            ->whereDate('date', '>=', $from)->whereDate('date', '<=', $to)->get()
            ->mapWithKeys(fn (CompanyHoliday $holiday): array => [$holiday->date->toDateString() => $holiday->name]);
    }

    /**
     * @param  list<string>  $scheduleIds
     * @return array<string, array<int, bool>>
     */
    private function weekdays(Tenant $tenant, array $scheduleIds): array
    {
        $result = [];
        $rows = DB::table('attendance_work_schedule_days as days')
            ->join('attendance_work_schedules as schedules', 'schedules.id', '=', 'days.work_schedule_id')
            ->where('days.tenant_id', $tenant->getKey())
            ->where('schedules.is_active', true)
            ->whereIn('days.work_schedule_id', $scheduleIds)
            ->get(['days.work_schedule_id', 'days.day_of_week', 'days.is_working_day']);
        foreach ($rows as $row) {
            $result[$row->work_schedule_id][(int) $row->day_of_week] = (bool) $row->is_working_day;
        }

        return $result;
    }
}

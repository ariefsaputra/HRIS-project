<?php

namespace App\Services\Attendance;

use App\Models\AttendanceRecord;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\LeaveRequest;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;

/**
 * Attendance outcomes per employee, including scheduled days without a record.
 */
class AttendanceSummaryService
{
    public function __construct(
        private readonly WorkdayCalendarService $calendar,
        private readonly EmployeeUserLinkService $links,
        private readonly ScheduleTimeResolver $timeResolver,
    ) {}

    /**
     * @param  array{from: string, to: string, employee_id?: string, search?: string|null, per_page?: int|string}  $filters
     * @return LengthAwarePaginator<int, array<string, mixed>>
     */
    public function forTenant(Tenant $tenant, array $filters): LengthAwarePaginator
    {
        $page = Employee::query()->where('tenant_id', $tenant->getKey())->where('status', 'active')
            ->when($filters['employee_id'] ?? null, fn ($query, $id) => $query->whereKey($id))
            ->when($filters['search'] ?? null, fn ($query, $search) => $query->matchingIdentity($search))
            ->orderBy('employee_number')->orderBy('id')
            ->paginate((int) ($filters['per_page'] ?? 20))->withQueryString();
        $summaries = $this->summaries($tenant, collect($page->items()), $filters['from'], $filters['to']);

        return $page->through(fn (Employee $employee): array => [
            'employee' => [
                'id' => $employee->id,
                'employee_number' => $employee->employee_number,
                'display_name' => $employee->display_name ?: trim($employee->first_name.' '.$employee->last_name),
            ],
            ...$summaries[$employee->id],
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    public function mine(Tenant $tenant, User $user, ?string $month): array
    {
        $employee = $this->links->currentForUser($tenant, $user)?->employee
            ?? throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        $start = Carbon::parse(($month ?? $this->today($tenant)->format('Y-m')).'-01');

        return [
            'month' => $start->format('Y-m'),
            ...$this->summaries($tenant, collect([$employee]), $start->toDateString(), $start->copy()->endOfMonth()->toDateString())[$employee->id],
        ];
    }

    /**
     * @param  Collection<int, Employee>  $employees
     * @return array<string, array<string, mixed>>
     */
    private function summaries(Tenant $tenant, Collection $employees, string $from, string $to): array
    {
        // A shift today can still start, so only finished dates can be absent.
        $lastFinished = $this->today($tenant)->subDay()->toDateString();
        $calendar = $this->calendar->days($tenant, $employees, $from, $to);
        $records = AttendanceRecord::query()->where('tenant_id', $tenant->getKey())
            ->whereIn('employee_id', $employees->pluck('id')->all())->whereNotNull('clocked_in_at')
            ->whereDate('work_date', '>=', $from)->whereDate('work_date', '<=', $to)
            ->get(['employee_id', 'work_date', 'status', 'late_minutes', 'worked_minutes'])->groupBy('employee_id');
        $leaves = LeaveRequest::query()->where('tenant_id', $tenant->getKey())
            ->whereIn('employee_id', $employees->pluck('id')->all())->where('status', 'approved')
            ->whereDate('start_date', '<=', $to)->whereDate('end_date', '>=', $from)
            ->get(['employee_id', 'start_date', 'end_date'])->groupBy('employee_id');

        $result = [];
        foreach ($employees as $employee) {
            $own = $records->get($employee->id, collect());
            $attended = $own->mapWithKeys(fn (AttendanceRecord $record): array => [$record->work_date->toDateString() => true]);
            $counts = [WorkdayCalendarService::WORKING => 0, WorkdayCalendarService::HOLIDAY => 0];
            $leaveDays = 0;
            $absentDates = [];
            foreach ($calendar[$employee->id] as $date => $kind) {
                if (isset($counts[$kind])) {
                    $counts[$kind]++;
                }
                if ($kind !== WorkdayCalendarService::WORKING || $attended->has($date)) {
                    continue;
                }
                if ($leaves->get($employee->id, collect())->contains(fn (LeaveRequest $leave): bool => $leave->start_date->toDateString() <= $date && $leave->end_date->toDateString() >= $date)) {
                    $leaveDays++;
                } elseif ($date <= $lastFinished) {
                    $absentDates[] = $date;
                }
            }

            $result[$employee->id] = [
                'from' => $from,
                'to' => $to,
                'scheduled_days' => $counts[WorkdayCalendarService::WORKING],
                'holiday_days' => $counts[WorkdayCalendarService::HOLIDAY],
                'present_days' => $attended->count(),
                'late_days' => $own->where('late_minutes', '>', 0)->count(),
                'missing_clock_out_days' => $own->where('status', 'missing_clock_out')->count(),
                'leave_days' => $leaveDays,
                'absent_days' => count($absentDates),
                'absent_dates' => $absentDates,
                'worked_minutes' => (int) $own->sum('worked_minutes'),
            ];
        }

        return $result;
    }

    private function today(Tenant $tenant): Carbon
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $tenant->getKey())->value('timezone');

        return Carbon::now(is_string($timezone) && $this->timeResolver->isValidIanaTimezone($timezone) ? $timezone : 'UTC');
    }
}

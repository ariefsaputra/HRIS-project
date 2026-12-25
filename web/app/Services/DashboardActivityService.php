<?php

namespace App\Services;

use App\Models\AttendanceCorrectionRequest;
use App\Models\AttendanceRecord;
use App\Models\CompanyHoliday;
use App\Models\Employee;
use App\Models\LeaveRequest;
use App\Models\OvertimeRequest;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Attendance\ScheduleTimeResolver;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;

/**
 * Recent activity for one company, or for every company the user administers.
 */
class DashboardActivityService
{
    private const TREND_DAYS = 7;

    private const AGENDA_DAYS = 30;

    private const LIST_SIZE = 5;

    public function __construct(private readonly ScheduleTimeResolver $timeResolver) {}

    /**
     * @return array{today: array{on_time: int, late: int, not_clocked_in: int}, trend: list<array{date: string, present: int}>, requests: Collection<int, array<string, mixed>>, agenda: Collection<int, array<string, mixed>>}
     */
    public function forUser(User $user): array
    {
        return $this->summarize($user->activeTenants()->wherePivotIn('role', ['owner', 'hr'])->with('companyProfile')->get());
    }

    /**
     * @return array{today: array{on_time: int, late: int, not_clocked_in: int}, trend: list<array{date: string, present: int}>, requests: Collection<int, array<string, mixed>>, agenda: Collection<int, array<string, mixed>>}
     */
    public function forTenant(Tenant $tenant): array
    {
        return $this->summarize([$tenant->loadMissing('companyProfile')]);
    }

    /**
     * @param  iterable<Tenant>  $tenants
     * @return array{today: array{on_time: int, late: int, not_clocked_in: int}, trend: list<array{date: string, present: int}>, requests: Collection<int, array<string, mixed>>, agenda: Collection<int, array<string, mixed>>}
     */
    private function summarize(iterable $tenants): array
    {
        $today = ['on_time' => 0, 'late' => 0, 'not_clocked_in' => 0];
        $trend = [];
        $requests = collect();
        $agenda = collect();

        foreach ($tenants as $tenant) {
            $timezone = $tenant->companyProfile?->timezone;
            $date = Carbon::now(is_string($timezone) && $this->timeResolver->isValidIanaTimezone($timezone) ? $timezone : 'UTC');
            $records = AttendanceRecord::query()->where('tenant_id', $tenant->id)->whereNotNull('clocked_in_at')
                ->whereDate('work_date', '>=', $date->copy()->subDays(self::TREND_DAYS - 1)->toDateString())
                ->whereDate('work_date', '<=', $date->toDateString())
                ->get(['employee_id', 'work_date', 'arrival_status']);
            $byDate = $records->groupBy(fn (AttendanceRecord $record): string => $record->work_date->toDateString());
            for ($offset = self::TREND_DAYS - 1; $offset >= 0; $offset--) {
                $day = $date->copy()->subDays($offset)->toDateString();
                $trend[$day] = ($trend[$day] ?? 0) + $byDate->get($day, collect())->count();
            }

            $current = $byDate->get($date->toDateString(), collect());
            $late = $current->where('arrival_status', 'late')->count();
            $today['late'] += $late;
            $today['on_time'] += $current->count() - $late;
            $today['not_clocked_in'] += Employee::query()->where('tenant_id', $tenant->id)->where('status', 'active')
                ->whereNotIn('id', $current->pluck('employee_id')->all())->count();

            $requests = $requests->concat($this->requests($tenant));
            $agenda = $agenda->concat($this->agenda($tenant, $date));
        }
        ksort($trend);

        return [
            'today' => $today,
            'trend' => collect($trend)->map(fn (int $present, string $day): array => ['date' => $day, 'present' => $present])
                ->values()->take(-self::TREND_DAYS)->values()->all(),
            'requests' => $requests->sortByDesc('submitted_at')->take(self::LIST_SIZE)->values(),
            'agenda' => $agenda->sortBy('date')->take(self::LIST_SIZE)->values(),
        ];
    }

    /**
     * @return Collection<int, array<string, mixed>>
     */
    private function requests(Tenant $tenant): Collection
    {
        $result = collect();
        foreach ([
            'leave' => [LeaveRequest::class, 'submitted_at'],
            'overtime' => [OvertimeRequest::class, 'submitted_at'],
            'attendance' => [AttendanceCorrectionRequest::class, 'created_at'],
        ] as $kind => [$model, $column]) {
            $items = $model::query()->where('tenant_id', $tenant->id)
                ->with(['employee' => fn ($query) => $query->withTrashed(), ...($kind === 'leave' ? ['leaveType'] : [])])
                ->orderByDesc($column)->limit(self::LIST_SIZE)->get();
            foreach ($items as $item) {
                $result->push([
                    'id' => $item->id,
                    'kind' => $kind,
                    'title' => $kind === 'leave' ? $item->leaveType->name : null,
                    'employee_name' => $this->name($item->employee),
                    'status' => $item->status,
                    'submitted_at' => $item->{$column}->utc()->toIso8601String(),
                ]);
            }
        }

        return $result;
    }

    /**
     * @return Collection<int, array<string, mixed>>
     */
    private function agenda(Tenant $tenant, Carbon $date): Collection
    {
        $from = $date->toDateString();
        $to = $date->copy()->addDays(self::AGENDA_DAYS)->toDateString();
        $holidays = CompanyHoliday::query()->where('tenant_id', $tenant->id)
            ->whereDate('date', '>=', $from)->whereDate('date', '<=', $to)
            ->orderBy('date')->limit(self::LIST_SIZE)->get()
            ->map(fn (CompanyHoliday $holiday): array => [
                'id' => $holiday->id, 'kind' => 'holiday', 'title' => $holiday->name, 'date' => $holiday->date->toDateString(),
            ]);
        $leaves = LeaveRequest::query()->where('tenant_id', $tenant->id)->where('status', 'approved')
            ->whereDate('start_date', '>=', $from)->whereDate('start_date', '<=', $to)
            ->with(['employee' => fn ($query) => $query->withTrashed()])
            ->orderBy('start_date')->limit(self::LIST_SIZE)->get()
            ->map(fn (LeaveRequest $leave): array => [
                'id' => $leave->id, 'kind' => 'leave', 'title' => $this->name($leave->employee), 'date' => $leave->start_date->toDateString(),
            ]);

        return $holidays->toBase()->concat($leaves);
    }

    private function name(Employee $employee): string
    {
        return $employee->display_name ?: trim($employee->first_name.' '.$employee->last_name);
    }
}

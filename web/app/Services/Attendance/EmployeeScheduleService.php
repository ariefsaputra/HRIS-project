<?php

namespace App\Services\Attendance;

use App\Models\AttendanceShift;
use App\Models\CompanyProfile;
use App\Models\User;
use App\Tenancy\TenantContext;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;

class EmployeeScheduleService
{
    private const MAX_DAYS = 31;

    public function __construct(
        private readonly TenantContext $tenantContext,
        private readonly ScheduleResolutionService $schedules,
        private readonly ScheduleTimeResolver $timeResolver,
        private readonly WorkdayCalendarService $calendar,
    ) {}

    /**
     * The employee's shifts by local work date, resolved with the same rules as
     * clocking. Without a range, the next 14 days including today.
     *
     * @return list<array<string, mixed>>
     */
    public function days(User $user, ?string $from, ?string $to): array
    {
        $timezone = $this->companyTimezone();
        $from ??= $to === null ? Carbon::now($timezone)->toDateString() : Carbon::parse($to)->subDays(13)->toDateString();
        $to ??= Carbon::parse($from)->addDays(13)->toDateString();

        if ($from > $to || Carbon::parse($from)->diffInDays(Carbon::parse($to)) >= self::MAX_DAYS) {
            throw ValidationException::withMessages([
                'to' => 'The schedule range must start on or before its end and cover at most 31 days.',
            ]);
        }

        $holidays = $this->calendar->holidays($this->tenantContext->current(), $from, $to);
        $days = [];
        for ($date = $from; $date <= $to; $date = Carbon::parse($date)->addDay()->toDateString()) {
            $days[] = [...$this->day($user, $date, $timezone), 'holiday' => $holidays->get($date)];
        }

        return $days;
    }

    /**
     * @return array<string, mixed>
     */
    private function day(User $user, string $date, string $timezone): array
    {
        $resolution = $this->schedules->resolveForUser($user, $this->noon($date, $timezone));
        if ($resolution['work_date'] !== null && $resolution['work_date'] !== $date) {
            // Noon at the company can be another date at a distant work location.
            $resolution = $this->schedules->resolveForUser($user, $this->noon($date, $resolution['timezone']));
        }
        $shift = $resolution['eligible'] ? $resolution['shift'] : null;

        return [
            'work_date' => $date,
            'status' => match (true) {
                $shift !== null => 'working',
                $resolution['reason'] === 'non_working_day' => 'day_off',
                default => 'unscheduled',
            },
            'timezone' => $resolution['timezone'],
            'schedule' => $resolution['work_schedule']?->name,
            'work_location' => $shift === null ? null : $resolution['work_location']?->name,
            'shift' => $shift === null ? null : $this->shift($shift, $resolution),
        ];
    }

    /**
     * @param  array<string, mixed>  $resolution
     * @return array<string, mixed>
     */
    private function shift(AttendanceShift $shift, array $resolution): array
    {
        return [
            'name' => $shift->name,
            'kind' => $shift->kind,
            'start_at' => $resolution['scheduled_start_at']?->format('Y-m-d\TH:i:s\Z'),
            'end_at' => $resolution['scheduled_end_at']?->format('Y-m-d\TH:i:s\Z'),
            'earliest_start_time' => $shift->earliest_start_time,
            'latest_start_time' => $shift->latest_start_time,
            'required_work_minutes' => $shift->required_work_minutes,
        ];
    }

    private function noon(string $date, string $timezone): DateTimeImmutable
    {
        return new DateTimeImmutable("{$date} 12:00:00", new DateTimeZone($timezone));
    }

    private function companyTimezone(): string
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $this->tenantContext->current()->getKey())->value('timezone');

        return is_string($timezone) && $this->timeResolver->isValidIanaTimezone($timezone) ? $timezone : 'UTC';
    }
}

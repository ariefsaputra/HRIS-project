<?php

namespace App\Services\Attendance;

use App\Models\AttendanceEvent;
use App\Models\AttendancePolicy;
use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\Employee;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Support\Facades\DB;
use LogicException;
use Throwable;

class AttendanceClosureService
{
    public const TRIGGER_SCHEDULER = 'scheduler';

    public const TRIGGER_CLOCK_IN = 'clock_in';

    public const TRIGGER_CORRECTION = 'correction';

    public function __construct(private readonly AttendanceCalculationService $calculations) {}

    /**
     * Calculate the departure outcome from the rules snapshotted at clock-in.
     *
     * @return array{
     *     status: string,
     *     early_departure_minutes: int,
     *     worked_minutes: int,
     *     unpaid_break_minutes: int,
     *     core_hours_covered: ?bool,
     *     on_time_from: ?DateTimeImmutable,
     *     closure_at: DateTimeImmutable
     * }
     */
    public function departure(AttendanceRecord $record, DateTimeImmutable $clockedOutAt): array
    {
        $snapshot = $record->rule_snapshot;

        return $this->calculations->departure(
            (new AttendanceShift)->forceFill($snapshot['shift']),
            $record->scheduled_end_at?->toDateTimeImmutable(),
            $record->scheduled_start_at?->toDateTimeImmutable(),
            $record->clocked_in_at->toDateTimeImmutable(),
            $clockedOutAt,
            $snapshot['breaks'],
            $record->shift_kind,
            $record->work_date->toDateString(),
            $record->timezone,
            (new AttendancePolicy)->forceFill($snapshot['policy'])->missing_clock_out_grace_minutes,
        );
    }

    public function isOverdue(AttendanceRecord $record, DateTimeImmutable $now): bool
    {
        return $record->status === 'clocked_in'
            && $now->getTimestamp() > $this->departure($record, $now)['closure_at']->getTimestamp();
    }

    /**
     * Close an open record whose clock-out window has passed. The caller must
     * hold the employee and record locks. No clock-out time is inferred.
     */
    public function closeIfOverdue(AttendanceRecord $record, DateTimeImmutable $now, string $trigger): bool
    {
        if (DB::transactionLevel() === 0) {
            throw new LogicException('Attendance closure requires a transaction holding the record lock.');
        }
        if (! $this->isOverdue($record, $now)) {
            return false;
        }

        $record->forceFill(['status' => 'missing_clock_out'])->save();
        AttendanceEvent::query()->create([
            'tenant_id' => $record->tenant_id,
            'attendance_record_id' => $record->getKey(),
            'event_type' => 'marked_missing_clock_out',
            'punch_slot' => null,
            'actor_user_id' => null,
            'occurred_at' => $this->databaseTime($now),
            'metadata' => [
                'trigger' => $trigger,
                'closure_at' => $this->departure($record, $now)['closure_at']->format('Y-m-d\TH:i:s.u\Z'),
            ],
        ]);

        return true;
    }

    /**
     * System operation across tenants; every mutation is scoped to the tenant
     * and employee that own the candidate record.
     *
     * @return array{closed: int, failed: int}
     */
    public function closeOverdue(DateTimeImmutable $now): array
    {
        $result = ['closed' => 0, 'failed' => 0];

        foreach (AttendanceRecord::query()->where('status', 'clocked_in')->lazyById(200) as $candidate) {
            try {
                if ($this->isOverdue($candidate, $now) && $this->closeCandidate($candidate, $now)) {
                    $result['closed']++;
                }
            } catch (Throwable $exception) {
                report($exception);
                $result['failed']++;
            }
        }

        return $result;
    }

    private function closeCandidate(AttendanceRecord $candidate, DateTimeImmutable $now): bool
    {
        return DB::transaction(function () use ($candidate, $now): bool {
            // Clock commands lock the employee before the record; keep that order.
            Employee::withTrashed()
                ->where('tenant_id', $candidate->tenant_id)
                ->whereKey($candidate->employee_id)
                ->lockForUpdate()
                ->firstOrFail();
            $record = AttendanceRecord::query()
                ->where('tenant_id', $candidate->tenant_id)
                ->whereKey($candidate->getKey())
                ->lockForUpdate()
                ->firstOrFail();

            return $this->closeIfOverdue($record, $now, self::TRIGGER_SCHEDULER);
        }, 3);
    }

    private function databaseTime(DateTimeImmutable $dateTime): string
    {
        return $dateTime->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s.u');
    }
}
